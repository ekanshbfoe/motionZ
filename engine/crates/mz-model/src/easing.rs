//! Easing curves applied to the segment **arriving** at a keyframe (spec 06 §3–4).
//!
//! Each curve maps segment progress `t` (0..1) to a blend factor. Outputs are not clamped, so
//! overshooting curves (elastic, Bézier with handles outside 0..1) extrapolate the value.
//! The formulas are motionZ's own; they cover the same families as common motion-design tools.

use serde::{Deserialize, Serialize};

use crate::noise::simplex2;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, Default)]
#[serde(tag = "type", rename_all = "camelCase")]
pub enum Easing {
    #[default]
    Linear,
    /// Holds the previous value until the keyframe is reached (a jump cut between values).
    Hold,
    /// CSS-style cubic Bézier through (0,0), (x1,y1), (x2,y2), (1,1). x handles are clamped to 0..1.
    CubicBezier { x1: f32, y1: f32, x2: f32, y2: f32 },
    /// `count` equal steps; each step's last `smoothing` fraction eases into the next.
    Steps { count: u32, smoothing: f32 },
    /// Reaches the target, then bounces `bounces` times with restitution `bounciness` (0..1).
    Bounce { bounces: u32, bounciness: f32 },
    /// Reaches the target and oscillates around it: `oscillations` half-cycles, `decay` ≥ 0.
    Elastic {
        oscillations: f32,
        decay: f32,
        amplitude: f32,
    },
    /// Swings between the two values `cycles` times and returns to the start value.
    /// `sharpness` blends sine (0) to triangle (1); `skew` moves each peak (0.5 = centred).
    Oscillate {
        cycles: f32,
        sharpness: f32,
        skew: f32,
        decay: f32,
    },
    /// Wanders randomly around a linear ramp; pinned to 0 and 1 at the ends.
    Noise {
        frequency: f32,
        magnitude: f32,
        seed: u32,
    },
    /// The base curve played backwards: `1 - base(1 - t)`.
    Reverse { base: Box<Easing> },
}

impl Easing {
    pub const EASE_IN: Easing = Easing::CubicBezier {
        x1: 0.42,
        y1: 0.0,
        x2: 1.0,
        y2: 1.0,
    };
    pub const EASE_OUT: Easing = Easing::CubicBezier {
        x1: 0.0,
        y1: 0.0,
        x2: 0.58,
        y2: 1.0,
    };
    pub const EASE_IN_OUT: Easing = Easing::CubicBezier {
        x1: 0.42,
        y1: 0.0,
        x2: 0.58,
        y2: 1.0,
    };

    pub fn apply(&self, t: f32) -> f32 {
        let t64 = t as f64;
        (match self {
            Easing::Linear => t64,
            Easing::Hold => {
                if t >= 1.0 {
                    1.0
                } else {
                    0.0
                }
            }
            Easing::CubicBezier { x1, y1, x2, y2 } => {
                cubic_bezier(*x1 as f64, *y1 as f64, *x2 as f64, *y2 as f64, t64)
            }
            Easing::Steps { count, smoothing } => steps(
                (*count).max(1) as f64,
                (*smoothing as f64).clamp(0.0, 1.0),
                t64,
            ),
            Easing::Bounce {
                bounces,
                bounciness,
            } => bounce(*bounces, (*bounciness as f64).clamp(0.0, 0.99), t64),
            Easing::Elastic {
                oscillations,
                decay,
                amplitude,
            } => elastic(
                (*oscillations as f64).max(0.0),
                (*decay as f64).max(0.0),
                *amplitude as f64,
                t64,
            ),
            Easing::Oscillate {
                cycles,
                sharpness,
                skew,
                decay,
            } => oscillate(
                (*cycles as f64).max(0.01),
                (*sharpness as f64).clamp(0.0, 1.0),
                (*skew as f64).clamp(0.01, 0.99),
                (*decay as f64).clamp(0.0, 1.0),
                t64,
            ),
            Easing::Noise {
                frequency,
                magnitude,
                seed,
            } => noise(*frequency as f64, *magnitude as f64, *seed, t64),
            Easing::Reverse { base } => 1.0 - base.apply(1.0 - t) as f64,
        }) as f32
    }

    /// Whether the curve can leave 0..1 (the graph editor widens its range for these).
    pub fn may_overshoot(&self) -> bool {
        match self {
            Easing::CubicBezier { y1, y2, .. } => {
                !(0.0..=1.0).contains(y1) || !(0.0..=1.0).contains(y2)
            }
            Easing::Elastic { .. } | Easing::Noise { .. } => true,
            Easing::Reverse { base } => base.may_overshoot(),
            _ => false,
        }
    }

    pub fn reversed(&self) -> Easing {
        match self {
            Easing::Linear => Easing::Linear,
            Easing::CubicBezier { x1, y1, x2, y2 } => Easing::CubicBezier {
                x1: 1.0 - x2,
                y1: 1.0 - y2,
                x2: 1.0 - x1,
                y2: 1.0 - y1,
            },
            Easing::Reverse { base } => (**base).clone(),
            other => Easing::Reverse {
                base: Box::new(other.clone()),
            },
        }
    }
}

fn bezier_coord(p1: f64, p2: f64, s: f64) -> f64 {
    // B(s) for control values 0, p1, p2, 1.
    let u = 1.0 - s;
    3.0 * u * u * s * p1 + 3.0 * u * s * s * p2 + s * s * s
}

fn bezier_slope(p1: f64, p2: f64, s: f64) -> f64 {
    let u = 1.0 - s;
    3.0 * u * u * p1 + 6.0 * u * s * (p2 - p1) + 3.0 * s * s * (1.0 - p2)
}

fn cubic_bezier(x1: f64, y1: f64, x2: f64, y2: f64, x: f64) -> f64 {
    let (x1, x2) = (x1.clamp(0.0, 1.0), x2.clamp(0.0, 1.0));
    if x1 == y1 && x2 == y2 {
        return x;
    }
    if x <= 0.0 || x >= 1.0 {
        // Extrapolate along the end tangents so values keep moving smoothly outside the segment.
        let (s, ys) = if x <= 0.0 { (0.0, 0.0) } else { (1.0, 1.0) };
        let dx = bezier_slope(x1, x2, s);
        let dy = bezier_slope(y1, y2, s);
        let k = if dx.abs() < 1e-9 { 0.0 } else { dy / dx };
        return ys + k * (x - s);
    }
    // Newton from x, falling back to bisection when the slope vanishes.
    let mut s = x;
    for _ in 0..8 {
        let err = bezier_coord(x1, x2, s) - x;
        if err.abs() < 1e-7 {
            return bezier_coord(y1, y2, s);
        }
        let d = bezier_slope(x1, x2, s);
        if d.abs() < 1e-6 {
            break;
        }
        s = (s - err / d).clamp(0.0, 1.0);
    }
    let (mut lo, mut hi) = (0.0, 1.0);
    s = x;
    for _ in 0..60 {
        let v = bezier_coord(x1, x2, s);
        if (v - x).abs() < 1e-9 {
            break;
        }
        if v < x {
            lo = s;
        } else {
            hi = s;
        }
        s = 0.5 * (lo + hi);
    }
    bezier_coord(y1, y2, s)
}

fn smoothstep(x: f64) -> f64 {
    let c = x.clamp(0.0, 1.0);
    c * c * (3.0 - 2.0 * c)
}

fn steps(n: f64, smoothing: f64, t: f64) -> f64 {
    if t >= 1.0 {
        return 1.0;
    }
    if t <= 0.0 {
        return 0.0;
    }
    let x = t * n;
    let k = x.floor();
    let frac = x - k;
    let ramp = if smoothing > 0.0 {
        smoothstep((frac - (1.0 - smoothing)) / smoothing)
    } else {
        0.0
    };
    (k + ramp) / n
}

const MAX_BOUNCES: u32 = 32;

/// Falls like a ball under gravity to 1, then bounces with restitution `e`.
/// Durations of successive arcs scale by `e`, heights by `e²`; total duration is normalised to 1.
fn bounce(bounces: u32, e: f64, t: f64) -> f64 {
    if t <= 0.0 {
        return 0.0;
    }
    // Two loops over the bounces run for every sample: a document asking for billions would
    // stall each frame. Past a few dozen the arcs are too small to see anyway.
    let bounces = bounces.min(MAX_BOUNCES);
    if t >= 1.0 || bounces == 0 && t >= 1.0 {
        return 1.0;
    }
    // First fall takes a half arc of unit length; bounce i takes a full arc of length 2·eⁱ.
    let mut total = 1.0;
    for i in 1..=bounces {
        total += 2.0 * e.powi(i as i32);
    }
    let x = t * total;
    if x < 1.0 {
        return x * x;
    }
    let mut start = 1.0;
    for i in 1..=bounces {
        let len = 2.0 * e.powi(i as i32);
        if x < start + len {
            let u = (x - start) / len * 2.0 - 1.0; // -1..1 across the arc
            let h = e.powi(2 * i as i32);
            return 1.0 - h * (1.0 - u * u);
        }
        start += len;
    }
    1.0
}

/// Damped oscillation that settles on 1: the envelope decays exponentially and is forced to 0 at t = 1.
fn elastic(oscillations: f64, decay: f64, amplitude: f64, t: f64) -> f64 {
    if t <= 0.0 {
        return 0.0;
    }
    if t >= 1.0 {
        return 1.0;
    }
    let omega = std::f64::consts::PI * (oscillations + 0.5);
    let envelope = (-decay * 5.0 * t).exp() * (1.0 - t * t * t);
    1.0 - envelope * (omega * t).cos() * amplitude.max(0.0)
        - (1.0 - amplitude.max(0.0)) * (1.0 - t).powi(3)
}

/// 0 → 1 → 0 per cycle, `cycles` times; a trailing partial cycle eases back to 0 at t = 1.
fn oscillate(cycles: f64, sharpness: f64, skew: f64, decay: f64, t: f64) -> f64 {
    let t = t.clamp(0.0, 1.0);
    let phase = (t * cycles).fract();
    let phase = if t >= 1.0 && cycles.fract() == 0.0 {
        0.0
    } else {
        phase
    };
    // Move the peak to `skew` within each cycle.
    let p = if phase < skew {
        0.5 * phase / skew
    } else {
        0.5 + 0.5 * (phase - skew) / (1.0 - skew)
    };
    let sine = 0.5 - 0.5 * (std::f64::consts::TAU * p).cos();
    let tri = 1.0 - (2.0 * p - 1.0).abs();
    let v = sine + (tri - sine) * sharpness;
    // Ensure the curve returns to 0 at the end even for fractional cycle counts.
    let end_fade = if cycles.fract() != 0.0 {
        smoothstep((1.0 - t) * cycles / cycles.fract().max(1e-3))
    } else {
        1.0
    };
    v * end_fade * (1.0 - decay * t)
}

/// A linear ramp plus band-limited noise whose envelope vanishes at both ends.
fn noise(frequency: f64, magnitude: f64, seed: u32, t: f64) -> f64 {
    let env = (1.0 - (2.0 * t - 1.0).abs().powi(3)).max(0.0);
    let s = seed as f64 * 7.31;
    let n = simplex2(frequency * 8.0 * t, s) + 0.5 * simplex2(frequency * 16.0 * t, s + 101.7);
    t + env * n * magnitude / 1.5
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn huge_bounce_counts_stay_fast() {
        let e = Easing::Bounce {
            bounces: u32::MAX,
            bounciness: 0.5,
        };
        let started = std::time::Instant::now();
        for i in 0..100 {
            let v = e.apply(i as f32 / 100.0);
            assert!(v.is_finite());
        }
        assert!(started.elapsed() < std::time::Duration::from_millis(50));
    }
    use proptest::prelude::*;

    fn all() -> Vec<Easing> {
        vec![
            Easing::Linear,
            Easing::EASE_IN,
            Easing::EASE_OUT,
            Easing::EASE_IN_OUT,
            Easing::CubicBezier {
                x1: 0.3,
                y1: -0.6,
                x2: 0.4,
                y2: 1.8,
            },
            Easing::Steps {
                count: 4,
                smoothing: 0.0,
            },
            Easing::Steps {
                count: 3,
                smoothing: 0.5,
            },
            Easing::Bounce {
                bounces: 3,
                bounciness: 0.5,
            },
            Easing::Elastic {
                oscillations: 3.0,
                decay: 0.5,
                amplitude: 1.0,
            },
            Easing::Noise {
                frequency: 1.0,
                magnitude: 0.5,
                seed: 7,
            },
            Easing::Reverse {
                base: Box::new(Easing::Bounce {
                    bounces: 2,
                    bounciness: 0.4,
                }),
            },
        ]
    }

    #[test]
    fn endpoints_are_exact() {
        for e in all() {
            assert!(e.apply(0.0).abs() < 1e-5, "{e:?} at 0 = {}", e.apply(0.0));
            assert!(
                (e.apply(1.0) - 1.0).abs() < 1e-5,
                "{e:?} at 1 = {}",
                e.apply(1.0)
            );
        }
    }

    #[test]
    fn oscillate_returns_to_start() {
        for cycles in [1.0f32, 2.0, 2.5, 3.7] {
            let e = Easing::Oscillate {
                cycles,
                sharpness: 0.3,
                skew: 0.5,
                decay: 0.0,
            };
            assert!(e.apply(0.0).abs() < 1e-5);
            assert!(
                e.apply(1.0).abs() < 1e-3,
                "cycles {cycles}: {}",
                e.apply(1.0)
            );
            assert!(e.apply(0.5 / cycles) > 0.99);
        }
    }

    #[test]
    fn hold_and_steps() {
        assert_eq!(Easing::Hold.apply(0.999), 0.0);
        assert_eq!(Easing::Hold.apply(1.0), 1.0);
        let s = Easing::Steps {
            count: 4,
            smoothing: 0.0,
        };
        assert_eq!(s.apply(0.3), 0.25);
        assert_eq!(s.apply(0.74), 0.5);
    }

    #[test]
    fn bezier_matches_known_values() {
        // ease-in-out is symmetric around (0.5, 0.5).
        let e = Easing::EASE_IN_OUT;
        assert!((e.apply(0.5) - 0.5).abs() < 1e-5);
        assert!((e.apply(0.25) + e.apply(0.75) - 1.0).abs() < 1e-5);
        // ease-in starts slow.
        assert!(Easing::EASE_IN.apply(0.2) < 0.1);
    }

    #[test]
    fn bezier_overshoot_and_extrapolation() {
        let e = Easing::CubicBezier {
            x1: 0.3,
            y1: -0.6,
            x2: 0.4,
            y2: 1.8,
        };
        assert!(e.may_overshoot());
        let peak = (1..100)
            .map(|i| e.apply(i as f32 / 100.0))
            .fold(f32::MIN, f32::max);
        assert!(peak > 1.0);
        // Beyond the ends the curve continues along its end tangents.
        let e = Easing::CubicBezier {
            x1: 0.2,
            y1: 0.4,
            x2: 0.8,
            y2: 0.6,
        };
        assert!((e.apply(-0.1) + 0.2).abs() < 1e-4);
        assert!((e.apply(1.1) - 1.2).abs() < 1e-4);
        assert_eq!(Easing::EASE_OUT.apply(1.2), 1.0);
    }

    #[test]
    fn reversal() {
        let r = Easing::EASE_IN.reversed();
        assert!((r.apply(0.3) - (1.0 - Easing::EASE_IN.apply(0.7))).abs() < 1e-4);
        assert_eq!(Easing::Linear.reversed(), Easing::Linear);
        let b = Easing::Bounce {
            bounces: 2,
            bounciness: 0.5,
        };
        assert_eq!(b.reversed().reversed(), b);
    }

    #[test]
    fn serde_shape() {
        let json = serde_json::to_string(&Easing::Steps {
            count: 3,
            smoothing: 0.25,
        })
        .unwrap();
        assert_eq!(json, r#"{"type":"steps","count":3,"smoothing":0.25}"#);
        let back: Easing = serde_json::from_str(r#"{"type":"linear"}"#).unwrap();
        assert_eq!(back, Easing::Linear);
    }

    proptest! {
        #[test]
        fn bezier_is_monotone_for_unit_handles(x1 in 0.0f32..1.0, y1 in 0.0f32..1.0, x2 in 0.0f32..1.0, y2 in 0.0f32..1.0, a in 0.0f32..1.0, b in 0.0f32..1.0) {
            let e = Easing::CubicBezier { x1, y1, x2, y2 };
            let (lo, hi) = if a < b { (a, b) } else { (b, a) };
            prop_assert!(e.apply(lo) <= e.apply(hi) + 1e-4);
            prop_assert!(e.apply(lo) >= -1e-4 && e.apply(hi) <= 1.0 + 1e-4);
        }

        #[test]
        fn bounce_stays_at_or_below_one(n in 0u32..8, e in 0.0f32..0.95, t in 0.0f32..1.0) {
            let v = Easing::Bounce { bounces: n, bounciness: e }.apply(t);
            prop_assert!((-1e-6..=1.0 + 1e-6).contains(&v), "{v}");
        }
    }
}
