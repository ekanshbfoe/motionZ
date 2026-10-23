//! MP4 export through a MediaCodec input surface (Android only).

mod encoder;
mod inspect;

pub use encoder::{export_mp4, make_proxy, ExportError, ExportReport, MediaFiles};
pub use inspect::{decode_frames_rgba, sample_times_us, video_document};
