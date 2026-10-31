//! Vector geometry (spec 05 §6.9–6.10, 17; ADR-0007).
//!
//! Shapes are built as `lyon` paths in element-local coordinates centred on the origin, then
//! tessellated into triangles the GPU draws (antialiased by MSAA). Tessellation tolerance follows
//! the on-screen scale, so small previews stay cheap and full-size exports stay smooth.

pub mod brush;
pub mod geometry;
pub mod handles;
pub mod shapes;
pub mod strokeops;
pub mod tess;

pub use geometry::geometry_path;
pub use lyon::math as lyon_math;
pub use lyon::path::Path;
pub use tess::{fill, path_bounds, stroke, Mesh, StrokeStyle};
