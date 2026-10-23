//! Audio engine (spec 19 §6, ADR-0006).
//!
//! Everything is computed per output block from the document, so playback, scrubbing and export
//! produce the same samples for the same timeline range:
//! - [`source::PcmSource`] gives random access to decoded media audio (frames at the media's rate);
//! - [`sinc::SincResampler`] reads any fractional source position with a windowed-sinc kernel,
//!   which handles sample-rate conversion and speed changes in one step and stays deterministic;
//! - [`mixer::Mixer`] schedules clips on the timeline (trim, loop, speed, reverse via the shared
//!   clip timing), applies keyframed volume as per-block linear ramps and smooth fades, mixes in
//!   f32 with headroom, and ends in a look-ahead [`limiter::Limiter`].

pub mod limiter;
pub mod mixer;
pub mod pcmfile;
pub mod sinc;
pub mod source;

/// The engine's mixing rate (Hz) and channel count.
pub const RATE: u32 = 48_000;
pub const CHANNELS: usize = 2;
