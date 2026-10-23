//! NDK media: extractor, codecs and muxer wrappers, probing, decoding (Android only).

pub mod audio;
mod decoder;
pub mod ndkmedia;
mod probe;
mod provider;

pub use audio::{decode_audio_to_pcm, DecodedAudio};
pub use decoder::{DecodedFrame, ReaderMode, VideoDecoder};
pub use probe::probe;
pub use provider::AndroidMediaProvider;
