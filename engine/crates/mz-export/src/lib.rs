//! Export (spec 20, ADR-0011).
//!
//! [`plan`] decides exactly which timeline time and presentation timestamp every output frame
//! gets; it is shared by every encoder so all formats agree frame for frame. The Android encoder
//! renders each planned frame into a MediaCodec input surface and muxes the result to MP4.

pub mod plan;
pub mod verify;

#[cfg(target_os = "android")]
pub mod android;

pub use plan::{ExportSettings, FrameJob, VideoCodec};
