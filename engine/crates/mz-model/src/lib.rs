//! The motionZ document model (spec: engine_blueprint 05, 06).
//!
//! Everything here is plain immutable data plus pure evaluation functions; rendering, playback,
//! export and the editor all evaluate the same model the same way.

pub mod easing;
pub mod interp;
pub mod math;
pub mod noise;
pub mod track;

pub use easing::Easing;
pub use interp::Interpolate;
pub use math::{Affine2, Color, Quat, Vec2, Vec3, Vec4};
pub use track::{EvalCtx, Keyframe, Modifier, Track, Wave};
