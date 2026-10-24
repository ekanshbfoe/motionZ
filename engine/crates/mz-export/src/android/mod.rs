//! MP4 export through a MediaCodec input surface (Android only).

mod encoder;
mod inspect;
mod mux;

pub use crate::ExportError;
pub use encoder::{export_aac, export_video, make_proxy, ExportReport, MediaFiles};
pub use inspect::{decode_frames_rgba, sample_times_us, video_document};
