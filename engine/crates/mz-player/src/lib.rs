//! Preview player (spec 12 §7–8).
//!
//! [`Player::spawn`] starts a render thread that owns the EGL context and the renderer. The UI
//! sends commands (surface, document, play/pause/seek); the thread renders frames paced by vsync
//! (window surfaces) or by the frame rate (offscreen), and keeps frame-time statistics.
//!
//! P4 uses a monotonic clock as the playback clock; P7 replaces it with the audio clock.

pub mod audio_clock;
#[cfg(target_os = "android")]
pub mod audio_out;
mod stats;
mod thread;

pub use stats::{FrameTimes, PlayerStats};
pub use thread::{Output, Player, PlayerError};
