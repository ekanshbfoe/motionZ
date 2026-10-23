//! Per-type interpolation between two keyframe values.

use crate::math::{Color, Quat, Vec2, Vec3, Vec4};

/// Blends `a` toward `b` by `u`. `u` is **not** clamped: overshooting easings extrapolate.
pub trait Interpolate: Clone {
    fn interpolate(a: &Self, b: &Self, u: f32) -> Self;
}

fn mix(a: f32, b: f32, u: f32) -> f32 {
    a + (b - a) * u
}

impl Interpolate for f32 {
    fn interpolate(a: &Self, b: &Self, u: f32) -> Self {
        mix(*a, *b, u)
    }
}

impl Interpolate for Vec2 {
    fn interpolate(a: &Self, b: &Self, u: f32) -> Self {
        Vec2::new(mix(a.x, b.x, u), mix(a.y, b.y, u))
    }
}

impl Interpolate for Vec3 {
    fn interpolate(a: &Self, b: &Self, u: f32) -> Self {
        Vec3::new(mix(a.x, b.x, u), mix(a.y, b.y, u), mix(a.z, b.z, u))
    }
}

impl Interpolate for Vec4 {
    fn interpolate(a: &Self, b: &Self, u: f32) -> Self {
        Vec4::new(
            mix(a.x, b.x, u),
            mix(a.y, b.y, u),
            mix(a.z, b.z, u),
            mix(a.w, b.w, u),
        )
    }
}

/// Straight-alpha sRGB, channel by channel (what users expect from a colour keyframe).
impl Interpolate for Color {
    fn interpolate(a: &Self, b: &Self, u: f32) -> Self {
        Color::rgba(
            mix(a.r, b.r, u),
            mix(a.g, b.g, u),
            mix(a.b, b.b, u),
            mix(a.a, b.a, u),
        )
    }
}

/// Shortest-arc spherical interpolation, falling back to normalised lerp for nearly equal rotations.
impl Interpolate for Quat {
    fn interpolate(a: &Self, b: &Self, u: f32) -> Self {
        let mut b = *b;
        let mut d = a.dot(b);
        if d < 0.0 {
            b = Quat {
                x: -b.x,
                y: -b.y,
                z: -b.z,
                w: -b.w,
            };
            d = -d;
        }
        if d > 0.9995 {
            return Quat {
                x: mix(a.x, b.x, u),
                y: mix(a.y, b.y, u),
                z: mix(a.z, b.z, u),
                w: mix(a.w, b.w, u),
            }
            .normalized();
        }
        let theta = d.clamp(-1.0, 1.0).acos();
        let s = theta.sin();
        let (wa, wb) = (((1.0 - u) * theta).sin() / s, (u * theta).sin() / s);
        Quat {
            x: a.x * wa + b.x * wb,
            y: a.y * wa + b.y * wb,
            z: a.z * wa + b.z * wb,
            w: a.w * wa + b.w * wb,
        }
    }
}

/// Discrete values hold the earlier keyframe until the next one is reached.
impl Interpolate for bool {
    fn interpolate(a: &Self, b: &Self, u: f32) -> Self {
        if u >= 1.0 {
            *b
        } else {
            *a
        }
    }
}

impl Interpolate for i64 {
    fn interpolate(a: &Self, b: &Self, u: f32) -> Self {
        (*a as f64 + (*b - *a) as f64 * u as f64).round() as i64
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn extrapolates_beyond_unit() {
        assert_eq!(f32::interpolate(&0.0, &10.0, 1.5), 15.0);
        assert_eq!(f32::interpolate(&0.0, &10.0, -0.5), -5.0);
    }

    #[test]
    fn slerp_takes_shortest_arc() {
        let a = Quat::from_euler_deg(0.0, 0.0, 10.0);
        let b = Quat::from_euler_deg(0.0, 0.0, 350.0);
        let mid = Quat::interpolate(&a, &b, 0.5);
        let expect = Quat::IDENTITY;
        assert!(mid.dot(expect).abs() > 0.9999, "{mid:?}");
    }

    #[test]
    fn discrete_values_hold() {
        assert!(!bool::interpolate(&false, &true, 0.99));
        assert!(bool::interpolate(&false, &true, 1.0));
        assert_eq!(i64::interpolate(&0, &10, 0.26), 3);
    }
}
