//! GPU layer (ADR-0003).
//!
//! - [`egl::EglContext`] creates an OpenGL ES 3 context: headless (surfaceless, or a 1×1
//!   pbuffer where surfaceless is missing) for export, thumbnails and host tests, or bound to an
//!   Android `ANativeWindow` for the preview.
//! - [`Gpu`] wraps `glow` with capability probing, textures, render targets, a program cache and
//!   a premultiplied-alpha textured-quad pipeline.
//!
//! On the host, Mesa's llvmpipe runs the same GLES code with no GPU, which is what golden tests use.

#[cfg(target_os = "android")]
pub mod android_image;
pub mod egl;
pub mod fx;
mod gpu;
mod msaa;
mod program;
mod texture;

pub use gpu::{
    BlendState, Caps, Gpu, GpuError, GradientPaint, GradientShape, MeshPaint, QuadDraw,
    MAX_GRADIENT_STOPS,
};
pub use msaa::MsaaTarget;
pub use program::ProgramId;
pub use texture::{Format, RenderTarget, Texture};
