//! Media probing and decoding (spec 19, ADR-0005).
//!
//! The platform-neutral parts (track descriptions, frame selection rules) build everywhere; the
//! NDK decoders build only for Android.

pub mod images;
mod info;
pub mod paths;
pub mod proxy;
pub mod retry;
pub mod select;
pub mod yuv;

#[cfg(target_os = "android")]
pub mod android;

pub use info::{MediaInfo, TrackInfo, TrackKind};
pub use select::FrameSelector;
