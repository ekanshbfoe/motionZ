//! Export (spec 20, ADR-0011).
//!
//! [`plan`] decides exactly which timeline time and presentation timestamp every output frame
//! gets; it is shared by every encoder so all formats agree frame for frame. The Android encoder
//! renders each planned frame into a MediaCodec input surface and muxes the result to MP4.

pub mod audio;
pub mod failure;
pub mod format;
pub mod images;
pub mod journal;
pub mod plan;
pub mod remux;
pub mod report;
mod scripts;
pub mod verify;

#[cfg(target_os = "android")]
pub mod android;

pub use format::{AudioFormat, Container, ExportFormat, StillFormat, VideoCodec};
pub use plan::{ExportSettings, FrameJob};

#[derive(Debug)]
pub struct ExportError(pub String);

impl std::fmt::Display for ExportError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for ExportError {}

impl From<mz_encode::EncodeError> for ExportError {
    fn from(e: mz_encode::EncodeError) -> Self {
        ExportError(e.0)
    }
}

impl From<std::io::Error> for ExportError {
    fn from(e: std::io::Error) -> Self {
        ExportError(e.to_string())
    }
}

pub(crate) fn err<E: std::fmt::Display>(what: &str) -> impl Fn(E) -> ExportError + '_ {
    move |e| ExportError(format!("{what}: {e}"))
}
