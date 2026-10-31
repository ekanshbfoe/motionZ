//! The compositor (spec 16).
//!
//! [`Renderer::render`] evaluates a scene at one timeline time and draws it, bottom to top, into
//! a render target or the window. Element geometry is authored in scene pixels around the
//! element's origin; a viewport transform scales scene pixels to target pixels, so the preview can
//! render at a reduced scale while export renders at full size from the same code.

pub mod bench;
mod layout;
mod native;
pub(crate) mod renderer;

pub use layout::{world_matrices, WorldTransform};
pub use mz_text::FontStore;
pub use renderer::content::{element_outline, local_bounds, shape_handles};
pub use renderer::{FrameStats, ImageProvider, NoImages, RenderError, RenderRequest, Renderer};
