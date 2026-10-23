//! Element transform (spec 05 §6.1, redesigned with an explicit anchor point).

use serde::{Deserialize, Serialize};

use crate::math::{Affine2, Vec2, Vec3};
use crate::track::{EvalCtx, Track};

/// Animatable placement of an element in its parent's pixel space (origin top-left, y down).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Transform {
    /// Where the anchor lands in the parent. `z` is depth for the camera (larger = farther).
    pub position: Track<Vec3>,
    /// The element-local point that sits at `position`; rotation and scale happen around it.
    pub anchor: Track<Vec2>,
    pub scale: Track<Vec2>,
    /// Degrees, clockwise on screen.
    pub rotation: Track<f32>,
    /// 3D tilt around the X and Y axes in degrees (used with a camera).
    pub tilt: Track<Vec2>,
    /// Shear angles in degrees along X and Y.
    pub skew: Track<Vec2>,
    /// 0..1.
    pub opacity: Track<f32>,
    /// Keeps scale x = y in the editor.
    pub uniform_scale: bool,
}

impl Default for Transform {
    fn default() -> Self {
        Transform {
            position: Track::fixed(Vec3::ZERO),
            anchor: Track::fixed(Vec2::ZERO),
            scale: Track::fixed(Vec2::ONE),
            rotation: Track::fixed(0.0),
            tilt: Track::fixed(Vec2::ZERO),
            skew: Track::fixed(Vec2::ZERO),
            opacity: Track::fixed(1.0),
            uniform_scale: true,
        }
    }
}

impl Transform {
    pub fn at(position: Vec3) -> Self {
        Transform {
            position: Track::fixed(position),
            ..Default::default()
        }
    }

    pub fn sample(&self, ctx: EvalCtx) -> TransformValue {
        TransformValue {
            position: self.position.sample_spatial(ctx),
            anchor: self.anchor.sample(ctx),
            scale: self.scale.sample(ctx),
            rotation: self.rotation.sample(ctx),
            tilt: self.tilt.sample(ctx),
            skew: self.skew.sample(ctx),
            opacity: self.opacity.sample(ctx).clamp(0.0, 1.0),
        }
    }

    pub fn is_animated(&self) -> bool {
        self.position.is_animated()
            || self.anchor.is_animated()
            || self.scale.is_animated()
            || self.rotation.is_animated()
            || self.tilt.is_animated()
            || self.skew.is_animated()
            || self.opacity.is_animated()
    }
}

/// A transform evaluated at one instant.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TransformValue {
    pub position: Vec3,
    pub anchor: Vec2,
    pub scale: Vec2,
    pub rotation: f32,
    pub tilt: Vec2,
    pub skew: Vec2,
    pub opacity: f32,
}

impl Default for TransformValue {
    fn default() -> Self {
        TransformValue {
            position: Vec3::ZERO,
            anchor: Vec2::ZERO,
            scale: Vec2::ONE,
            rotation: 0.0,
            tilt: Vec2::ZERO,
            skew: Vec2::ZERO,
            opacity: 1.0,
        }
    }
}

impl TransformValue {
    /// Element-local → parent: `T(position) · R(rotation) · K(skew) · S(scale) · T(-anchor)`.
    /// Tilt and depth are applied by the camera, not here.
    pub fn matrix(&self) -> Affine2 {
        Affine2::translate(self.position.x, self.position.y)
            .then_after(Affine2::rotate_deg(self.rotation))
            .then_after(Affine2::skew(
                self.skew.x.to_radians(),
                self.skew.y.to_radians(),
            ))
            .then_after(Affine2::scale(self.scale.x, self.scale.y))
            .then_after(Affine2::translate(-self.anchor.x, -self.anchor.y))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn anchor_lands_on_position_and_is_the_pivot() {
        let t = TransformValue {
            position: Vec3::new(100.0, 50.0, 0.0),
            anchor: Vec2::new(10.0, 10.0),
            scale: Vec2::new(2.0, 2.0),
            rotation: 90.0,
            ..Default::default()
        };
        let m = t.matrix();
        let a = m.apply(Vec2::new(10.0, 10.0));
        assert!((a.x - 100.0).abs() < 1e-4 && (a.y - 50.0).abs() < 1e-4);
        // A point 1 px right of the anchor ends up 2 px below the position (90° clockwise, ×2).
        let p = m.apply(Vec2::new(11.0, 10.0));
        assert!((p.x - 100.0).abs() < 1e-4 && (p.y - 52.0).abs() < 1e-4);
    }

    #[test]
    fn opacity_is_clamped_on_sample() {
        let t = Transform {
            opacity: Track::fixed(1.4),
            ..Default::default()
        };
        assert_eq!(t.sample(EvalCtx::new(0.0, 0.0)).opacity, 1.0);
    }
}
