//! Journal → container (ADR-0017): the encoders' samples, in the order they were produced, are
//! written into MP4 or MOV (ISO-BMFF writer) or MKV/WebM (Matroska writer). H.264/HEVC arrive
//! as Annex-B and are converted to length-prefixed NAL units with an `avcC` / `hvcC` record.

use std::collections::HashMap;
use std::fs::File;
use std::io::{BufWriter, Write};
use std::path::Path;

use mz_encode::mkv::{MkvWriter, Track, TrackKind};
use mz_encode::mov::{MovCodec, MovTrack, MovWriter};
use mz_encode::nal;

use crate::format::Container;
use crate::journal::{self, Reader, RecordKind, TrackFormat, FLAG_KEY_FRAME};
use crate::ExportError;

fn no_config() -> ExportError {
    ExportError("encoder gave no codec configuration".into())
}

fn hevc(f: &TrackFormat) -> bool {
    f.mime == "video/hevc"
}

fn annexb(f: &TrackFormat) -> bool {
    matches!(f.mime.as_str(), "video/avc" | "video/hevc")
}

fn sets(f: &TrackFormat) -> Vec<(u8, &[u8])> {
    let parts: Vec<&[u8]> = f.csd.iter().map(Vec::as_slice).collect();
    nal::parameter_sets(&parts, hevc(f))
}

fn mov_track(f: &TrackFormat) -> Result<MovTrack, ExportError> {
    let codec = match f.mime.as_str() {
        "video/avc" => MovCodec::Avc(nal::avcc(&sets(f)).ok_or_else(no_config)?),
        "video/hevc" => MovCodec::Hevc(nal::hvcc(&sets(f)).ok_or_else(no_config)?),
        "audio/mp4a-latm" => MovCodec::Aac(f.csd.first().cloned().ok_or_else(no_config)?),
        m => return Err(ExportError(format!("{m} cannot go in MP4/MOV"))),
    };
    Ok(MovTrack {
        codec,
        width: f.width,
        height: f.height,
        rate: f.rate,
        channels: f.channels as u16,
    })
}

fn mkv_track(f: &TrackFormat, alpha: bool) -> Result<Track, ExportError> {
    let video = TrackKind::Video {
        width: f.width,
        height: f.height,
        alpha,
    };
    let audio = TrackKind::Audio {
        rate: f.rate,
        channels: f.channels,
    };
    let (kind, codec, private) = match f.mime.as_str() {
        "video/avc" => (
            video,
            "V_MPEG4/ISO/AVC",
            Some(nal::avcc(&sets(f)).ok_or_else(no_config)?),
        ),
        "video/hevc" => (
            video,
            "V_MPEGH/ISO/HEVC",
            Some(nal::hvcc(&sets(f)).ok_or_else(no_config)?),
        ),
        "video/x-vnd.on2.vp9" => (video, "V_VP9", None),
        "video/av01" => (video, "V_AV1", f.csd.first().cloned()),
        "audio/mp4a-latm" => (audio, "A_AAC", f.csd.first().cloned()),
        "audio/opus" => (audio, "A_OPUS", f.csd.first().cloned()),
        m => return Err(ExportError(format!("{m} cannot go in Matroska"))),
    };
    // Opus: csd-1 is the pre-skip in nanoseconds.
    let codec_delay_ns = match f.csd.get(1) {
        Some(b) if f.mime == "audio/opus" && b.len() >= 8 => {
            u64::from_le_bytes(b[..8].try_into().unwrap())
        }
        _ => 0,
    };
    Ok(Track {
        kind,
        codec: codec.into(),
        private,
        codec_delay_ns,
    })
}

enum Writer {
    Mov(MovWriter<BufWriter<File>>),
    Mkv(MkvWriter<BufWriter<File>>),
}

/// Writes the journal at `journal` (for `key`) into `out`. `frame_us` are the nominal sample
/// durations of video and audio; `alpha` pairs alpha records with video frames (WebM).
pub fn mux_journal(
    journal_file: &Path,
    key: u64,
    container: Container,
    out: &Path,
    frame_us: [i64; 2],
    alpha: bool,
) -> Result<(), ExportError> {
    let records =
        journal::read(journal_file, key)?.ok_or_else(|| ExportError("journal missing".into()))?;
    let formats = journal::formats(&records);
    if formats.is_empty() {
        return Err(ExportError("the encoders produced nothing".into()));
    }
    // Writer track index per journal track.
    let mut index: HashMap<u8, usize> = HashMap::new();
    for (i, f) in formats.iter().enumerate() {
        index.insert(f.track, i);
    }
    let file = BufWriter::new(File::create(out)?);
    let mut w = match container {
        Container::Mp4 | Container::Mov => Writer::Mov(MovWriter::new(
            file,
            container == Container::Mov,
            formats.iter().map(mov_track).collect::<Result<_, _>>()?,
        )?),
        c => Writer::Mkv(MkvWriter::new(
            file,
            c == Container::Webm,
            formats
                .iter()
                .map(|f| mkv_track(f, alpha && f.track == 0))
                .collect::<Result<_, _>>()?,
        )?),
    };
    let mut rd = Reader::open(journal_file)?;
    let alphas: HashMap<i64, &journal::Record> = records
        .iter()
        .filter(|r| r.kind == RecordKind::Alpha)
        .map(|r| (r.pts_us, r))
        .collect();
    let by_track: HashMap<u8, &TrackFormat> = formats.iter().map(|f| (f.track, f)).collect();
    for r in &records {
        crate::report::check_cancel()?;
        let track = match r.kind {
            RecordKind::Video => 0u8,
            RecordKind::Audio => 1,
            _ => continue,
        };
        let (Some(&i), Some(f)) = (index.get(&track), by_track.get(&track)) else {
            continue;
        };
        let raw = rd.data(r)?;
        let data = if annexb(f) {
            nal::to_length_prefixed(&raw, hevc(f))
        } else {
            raw
        };
        let key = track == 1 || r.flags & FLAG_KEY_FRAME != 0;
        let dur = frame_us[track as usize];
        match &mut w {
            Writer::Mov(m) => m.write(i, r.pts_us, dur, key, &data)?,
            Writer::Mkv(m) => {
                let a = match (track, alphas.get(&r.pts_us)) {
                    (0, Some(ar)) if alpha => Some(rd.data(ar)?),
                    _ => None,
                };
                m.write(i, r.pts_us, dur, key, &data, a.as_deref())?
            }
        }
    }
    match w {
        Writer::Mov(m) => m.finish()?.flush()?,
        Writer::Mkv(m) => m.finish()?.flush()?,
    }
    Ok(())
}
