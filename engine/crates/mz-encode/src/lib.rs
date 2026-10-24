//! Export writers that do not need a platform codec (ADR-0017): palettes and GIF, animated
//! WebP, PNG/JPEG stills, zipped PNG sequences, WAV and FLAC audio, and the Matroska/WebM and
//! MOV containers that carry MediaCodec output.

pub mod flac;
pub mod gif;
pub mod mkv;
pub mod mov;
pub mod nal;
pub mod palette;
pub mod sequence;
pub mod still;
pub mod wav;
pub mod webp;

/// One RGBA8 frame, rows top-down, straight (not premultiplied) alpha.
#[derive(Clone, Copy, Debug)]
pub struct Frame<'a> {
    pub width: u32,
    pub height: u32,
    pub rgba: &'a [u8],
}

#[derive(Debug)]
pub struct EncodeError(pub String);

impl std::fmt::Display for EncodeError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for EncodeError {}

impl From<std::io::Error> for EncodeError {
    fn from(e: std::io::Error) -> Self {
        EncodeError(e.to_string())
    }
}

pub(crate) fn err<E: std::fmt::Display>(what: &'static str) -> impl Fn(E) -> EncodeError {
    move |e| EncodeError(format!("{what}: {e}"))
}

/// Running frame timing in whole units (centiseconds for GIF, ms for WebP): frame `i` ends at
/// `round((i + 1) × unit_per_frame)`, so rounding never accumulates into drift.
pub(crate) fn frame_end(index: u64, units_per_frame: f64) -> u64 {
    ((index + 1) as f64 * units_per_frame).round() as u64
}
