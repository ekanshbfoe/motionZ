//! NDK media: extractor, codecs and muxer wrappers, probing, decoding (Android only).

mod decoder;
pub mod ndkmedia;
mod probe;
mod provider;

pub use decoder::{DecodedFrame, VideoDecoder};
pub use probe::probe;
pub use provider::AndroidMediaProvider;
