//! The motionZ document model (spec: engine_blueprint 05, 06).
//!
//! Everything here is plain immutable data plus pure evaluation functions; rendering, playback,
//! export and the editor all evaluate the same model the same way. Elements are shared with
//! `Arc`, so an edit copies only the path from the root to the changed element.

pub mod components;
pub mod content;
pub mod document;
pub mod easing;
pub mod effect;
pub mod element;
#[cfg(any(test, feature = "fixtures"))]
pub mod fixtures;
pub mod ids;
pub mod interp;
pub mod math;
pub mod noise;
pub mod paint;
pub mod scene;
pub mod text_animator;
pub mod timing;
pub mod track;
pub mod transform;
pub mod visit;

pub use content::Content;
pub use document::{Document, Header, MediaItem, MediaKind, ProjectKind, FORMAT_VERSION};
pub use easing::Easing;
pub use effect::{EffectInstance, Param};
pub use element::{Element, Label, PathFollow};
pub use ids::Id;
pub use interp::Interpolate;
pub use math::{Affine2, Color, Quat, Vec2, Vec3, Vec4};
pub use paint::{BlendMode, Fill};
pub use scene::{Marker, Scene};
pub use timing::{ClipTiming, Speed, SpeedKey};
pub use track::{EvalCtx, Keyframe, Modifier, Track, Wave};
pub use transform::{Transform, TransformValue};
