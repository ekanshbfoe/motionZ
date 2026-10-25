//! Audio-only export to WAV or FLAC: the project mix at the mixer rate, rendered in blocks.
//! (AAC goes through MediaCodec on Android.)

use std::fs::File;
use std::io::BufWriter;
use std::path::Path;
use std::time::Instant;

use mz_audio::mixer::{AudioProvider, Mixer};
use mz_audio::{CHANNELS, RATE};
use mz_encode::flac::FlacWriter;
use mz_encode::wav::WavWriter;
use mz_model::Document;

use crate::format::{AudioFormat, ExportFormat};
use crate::plan::ExportSettings;
use crate::report::{self, Counted, Stage};
use crate::ExportError;

const BLOCK: usize = 4096;

#[derive(Clone, Debug, PartialEq)]
pub struct AudioReport {
    pub frames: u64,
    pub elapsed_ms: u64,
    pub bytes: u64,
}

/// Mixes `doc` over the export range into `out`; `progress(done, total)` per block (in audio
/// frames, scaled to u32), false cancels.
pub fn export_audio(
    doc: &Document,
    s: &ExportSettings,
    out: &Path,
    sources: &mut dyn AudioProvider,
    mut progress: impl FnMut(u32, u32) -> bool,
) -> Result<AudioReport, ExportError> {
    let started = Instant::now();
    let kind = match s.format {
        ExportFormat::Audio(k @ (AudioFormat::Wav | AudioFormat::Flac)) => k,
        _ => return Err(ExportError("WAV or FLAC expected".into())),
    };
    let part = report::part_path(out);
    let result = write(doc, s, kind, &part, sources, &mut progress);
    report::finish_part(&part, out, result)?;
    Ok(AudioReport {
        frames: s.audio_frames(RATE) as u64,
        elapsed_ms: started.elapsed().as_millis() as u64,
        bytes: std::fs::metadata(out).map(|m| m.len()).unwrap_or(0),
    })
}

fn write(
    doc: &Document,
    s: &ExportSettings,
    kind: AudioFormat,
    out: &Path,
    sources: &mut dyn AudioProvider,
    progress: &mut impl FnMut(u32, u32) -> bool,
) -> Result<(), ExportError> {
    let file = BufWriter::new(Counted::new(File::create(out)?));
    enum Sink {
        Wav(WavWriter<BufWriter<Counted<File>>>),
        Flac(FlacWriter<BufWriter<Counted<File>>>),
    }
    let mut sink = match kind {
        AudioFormat::Wav => Sink::Wav(WavWriter::new(file, RATE, CHANNELS as u16)?),
        _ => Sink::Flac(FlacWriter::new(file, RATE, CHANNELS)?),
    };
    let total = s.audio_frames(RATE);
    let first = s.start * RATE as i64 / 1000;
    let mut mixer = Mixer::new();
    let mut buf = vec![0f32; BLOCK * CHANNELS];
    let mut done = 0i64;
    let scale = |v: i64| (v * 1000 / total.max(1)) as u32;
    report::stage(Stage::Audio);
    while done < total {
        let n = (BLOCK as i64).min(total - done) as usize;
        let b = &mut buf[..n * CHANNELS];
        mixer.render(doc, first + done, b, sources);
        match &mut sink {
            Sink::Wav(w) => w.write(b)?,
            Sink::Flac(f) => f.write(b)?,
        }
        done += n as i64;
        if !progress(scale(done), 1000) {
            return Err(ExportError("cancelled".into()));
        }
    }
    report::stage(Stage::Package);
    match sink {
        Sink::Wav(w) => {
            w.finish()?;
        }
        Sink::Flac(f) => {
            f.finish()?;
        }
    }
    match kind {
        AudioFormat::Wav => report::verify(out, 8, b"WAVE"),
        _ => report::verify(out, 0, b"fLaC"),
    }
}
