//! Time for motionZ (spec: engine_blueprint 06 §2, §6, §8).
//!
//! - Timeline time is integer milliseconds ([`Ms`]); media and presentation time are nanoseconds.
//! - Frame rates are exact rationals ([`FrameRate`]), so 29.97 fps is 30000/1001, not a float.
//! - Every frame↔time conversion lives here and is shared by preview and export, so both
//!   always agree on which frame is shown at which time.

mod frame_rate;
mod lifespan;
mod time_map;

pub use frame_rate::{FrameRate, FrameRateError};
pub use lifespan::{media_time, Lifespan, MediaRange};
pub use time_map::{SpeedPoint, TimeMap, MIN_SPEED};

/// Timeline time in milliseconds.
pub type Ms = i64;

/// Nanoseconds per millisecond.
pub const NS_PER_MS: i64 = 1_000_000;
