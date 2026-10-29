//! MP4 export through a MediaCodec input surface (Android only).

mod alpha;
mod encoder;
mod inspect;
mod mux;

pub use crate::ExportError;
pub use alpha::export_alpha_webm;
pub use encoder::{export_aac, export_video, make_proxy, ExportReport, MediaFiles};
pub use inspect::{decode_frames_rgba, decode_frames_rgba_via, sample_times_us, video_document};
