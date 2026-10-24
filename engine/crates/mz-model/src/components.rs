//! Values as plain number lists, for scripts (P14): a number is one component, vectors and
//! colours several.

use crate::math::{Color, Quat, Vec2, Vec3, Vec4};

pub trait Components: Sized {
    fn components(&self) -> Vec<f64>;
    /// `None` when `c` has too few components.
    fn from_components(c: &[f64]) -> Option<Self>;
}

impl Components for f32 {
    fn components(&self) -> Vec<f64> {
        vec![*self as f64]
    }
    fn from_components(c: &[f64]) -> Option<Self> {
        Some(*c.first()? as f32)
    }
}

impl Components for Vec2 {
    fn components(&self) -> Vec<f64> {
        vec![self.x as f64, self.y as f64]
    }
    fn from_components(c: &[f64]) -> Option<Self> {
        (c.len() >= 2).then(|| Vec2::new(c[0] as f32, c[1] as f32))
    }
}

impl Components for Vec3 {
    fn components(&self) -> Vec<f64> {
        vec![self.x as f64, self.y as f64, self.z as f64]
    }
    /// Two components keep z at 0 (a 2D position).
    fn from_components(c: &[f64]) -> Option<Self> {
        (c.len() >= 2).then(|| {
            Vec3::new(
                c[0] as f32,
                c[1] as f32,
                c.get(2).copied().unwrap_or(0.0) as f32,
            )
        })
    }
}

impl Components for Vec4 {
    fn components(&self) -> Vec<f64> {
        vec![self.x as f64, self.y as f64, self.z as f64, self.w as f64]
    }
    fn from_components(c: &[f64]) -> Option<Self> {
        (c.len() >= 4).then(|| Vec4::new(c[0] as f32, c[1] as f32, c[2] as f32, c[3] as f32))
    }
}

impl Components for Color {
    fn components(&self) -> Vec<f64> {
        vec![self.r as f64, self.g as f64, self.b as f64, self.a as f64]
    }
    /// Three components are opaque.
    fn from_components(c: &[f64]) -> Option<Self> {
        (c.len() >= 3).then(|| {
            Color::rgba(
                c[0] as f32,
                c[1] as f32,
                c[2] as f32,
                c.get(3).copied().unwrap_or(1.0) as f32,
            )
        })
    }
}

impl Components for Quat {
    fn components(&self) -> Vec<f64> {
        vec![self.x as f64, self.y as f64, self.z as f64, self.w as f64]
    }
    fn from_components(c: &[f64]) -> Option<Self> {
        (c.len() >= 4).then(|| Quat {
            x: c[0] as f32,
            y: c[1] as f32,
            z: c[2] as f32,
            w: c[3] as f32,
        })
    }
}
