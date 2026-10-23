//! Decodes a file's audio track into a PCM cache file (see `mz_audio::pcmfile`).

use std::path::Path;
use std::time::{Duration, Instant};

use mz_audio::pcmfile::PcmWriter;

use crate::android::ndkmedia::{Codec, Extractor, MediaError, Output, BUFFER_FLAG_END_OF_STREAM};

const PCM_16BIT: i32 = 2;
const PCM_FLOAT: i32 = 4;

#[derive(Clone, Debug, PartialEq)]
pub struct DecodedAudio {
    pub sample_rate: u32,
    pub channels: u16,
    pub frames: u64,
}

/// Decodes the first audio track of `src` into `dst`. Fails if there is no audio track.
pub fn decode_audio_to_pcm(src: &Path, dst: &Path) -> Result<DecodedAudio, MediaError> {
    let ex = Extractor::open(src)?;
    let (track, mut format) = (0..ex.track_count())
        .find_map(|i| {
            let mut f = ex.track_format(i)?;
            f.str("mime")
                .filter(|m| m.starts_with("audio/"))
                .map(|_| ())?;
            Some((i, f))
        })
        .ok_or_else(|| MediaError("no audio track".into()))?;
    let mime = format.str("mime").unwrap_or_default().to_owned();
    let mut rate = format.i32("sample-rate").unwrap_or(48_000) as u32;
    let mut channels = format.i32("channel-count").unwrap_or(2).max(1) as u16;
    ex.select(track)?;
    let mut codec = Codec::decoder(&mime)?;
    codec.configure(&format, None, false)?;
    codec.start()?;
    let mut writer: Option<PcmWriter> = None;
    let mut encoding = PCM_16BIT;
    let mut sample = vec![0u8; 1 << 20];
    let mut input_done = false;
    let started = Instant::now();
    let mut scratch_f32: Vec<f32> = Vec::new();
    let mut scratch_i16: Vec<i16> = Vec::new();
    loop {
        if started.elapsed() > Duration::from_secs(600) {
            return Err(MediaError("audio decode timed out".into()));
        }
        while !input_done {
            let Some(idx) = codec.dequeue_input(Duration::ZERO) else {
                break;
            };
            let buf = codec.input_buffer(idx);
            match ex.read_sample(&mut sample) {
                Some(n) if n <= buf.len() => {
                    buf[..n].copy_from_slice(&sample[..n]);
                    codec.queue_input(idx, n, ex.sample_time(), 0)?;
                    ex.advance();
                }
                Some(n) => {
                    return Err(MediaError(format!(
                        "audio sample of {n} bytes exceeds codec buffer"
                    )))
                }
                None => {
                    codec.queue_input(idx, 0, 0, BUFFER_FLAG_END_OF_STREAM)?;
                    input_done = true;
                }
            }
        }
        match codec.dequeue_output(Duration::from_millis(10))? {
            Output::FormatChanged => {
                if let Some(mut f) = codec.output_format() {
                    rate = f.i32("sample-rate").unwrap_or(rate as i32) as u32;
                    channels = f.i32("channel-count").unwrap_or(channels as i32).max(1) as u16;
                    encoding = f.i32("pcm-encoding").unwrap_or(PCM_16BIT);
                    let _ = f.str("mime");
                }
            }
            Output::Buffer(info) => {
                if writer.is_none() {
                    writer = Some(
                        PcmWriter::create(dst, rate, channels)
                            .map_err(|e| MediaError(e.to_string()))?,
                    );
                }
                let w = writer.as_mut().unwrap();
                let bytes = codec.output_buffer(&info);
                let res = if encoding == PCM_FLOAT {
                    scratch_f32.clear();
                    scratch_f32.extend(
                        bytes
                            .chunks_exact(4)
                            .map(|b| f32::from_le_bytes([b[0], b[1], b[2], b[3]])),
                    );
                    w.write_f32(&scratch_f32)
                } else {
                    scratch_i16.clear();
                    scratch_i16.extend(
                        bytes
                            .chunks_exact(2)
                            .map(|b| i16::from_le_bytes([b[0], b[1]])),
                    );
                    w.write_i16(&scratch_i16)
                };
                res.map_err(|e| MediaError(e.to_string()))?;
                codec.release_output(info.index, false);
                if info.flags & BUFFER_FLAG_END_OF_STREAM != 0 {
                    break;
                }
            }
            Output::TryAgain | Output::BuffersChanged => {}
        }
    }
    let writer = match writer {
        Some(w) => w,
        None => PcmWriter::create(dst, rate, channels).map_err(|e| MediaError(e.to_string()))?,
    };
    let frames = writer.finish().map_err(|e| MediaError(e.to_string()))?;
    Ok(DecodedAudio {
        sample_rate: rate,
        channels,
        frames,
    })
}
