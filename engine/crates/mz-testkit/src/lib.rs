//! Test support shared by engine crates (PLAN.md §3.1).
//!
//! - [`image::Rgba8Image`] holds straight-alpha or premultiplied RGBA8 pixels.
//! - [`golden`] compares a rendered image against a stored golden with a per-channel
//!   maximum delta and a mean SSIM over luma, and can (re)write goldens on request.

pub mod golden;
pub mod image;
pub mod ssim;
