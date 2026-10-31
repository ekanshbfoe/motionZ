//! Animatable values (spec 06 §3, §5).
//!
//! A [`Track`] is either a static value or a list of keyframes sorted by time. Keyframe time is a
//! **fraction of the element's lifespan** (0 = start, 1 = end; values outside are allowed). The
//! easing of a keyframe shapes the segment that **arrives** at it. Before the first keyframe and
//! after the last the value holds. Procedural [`Modifier`]s run after keyframe evaluation.

use serde::{Deserialize, Serialize};

use crate::easing::Easing;
use crate::interp::Interpolate;
use crate::math::{Color, Quat, Vec2, Vec3, Vec4};
use crate::noise::simplex2;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Keyframe<T> {
    /// Lifespan fraction.
    pub t: f64,
    pub value: T,
    /// Shapes the segment that ends at this keyframe.
    #[serde(default, skip_serializing_if = "is_linear")]
    pub easing: Easing,
    /// For positions: pass through this key on a smooth curve instead of a corner.
    #[serde(default, skip_serializing_if = "is_false")]
    pub smooth: bool,
}

fn is_linear(e: &Easing) -> bool {
    *e == Easing::Linear
}

fn is_false(b: &bool) -> bool {
    !*b
}

impl<T> Keyframe<T> {
    pub fn new(t: f64, value: T) -> Self {
        Self {
            t,
            value,
            easing: Easing::Linear,
            smooth: false,
        }
    }

    pub fn eased(mut self, easing: Easing) -> Self {
        self.easing = easing;
        self
    }
}

/// Where and how fast a value is evaluated.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct EvalCtx {
    /// Lifespan fraction.
    pub p: f64,
    /// Seconds since the element started (drives modifiers).
    pub seconds: f64,
}

impl EvalCtx {
    pub fn new(p: f64, seconds: f64) -> Self {
        Self { p, seconds }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum Wave {
    #[default]
    Sine,
    Triangle,
    Square,
    Saw,
}

impl Wave {
    /// One cycle per unit of `x`, range -1..1, starting at 0 and rising.
    pub fn sample(self, x: f64) -> f64 {
        let f = x.rem_euclid(1.0);
        match self {
            Wave::Sine => (std::f64::consts::TAU * x).sin(),
            Wave::Triangle => {
                if f < 0.25 {
                    4.0 * f
                } else if f < 0.75 {
                    2.0 - 4.0 * f
                } else {
                    4.0 * f - 4.0
                }
            }
            Wave::Square => {
                if f < 0.5 {
                    1.0
                } else {
                    -1.0
                }
            }
            Wave::Saw => {
                if f < 0.5 {
                    2.0 * f
                } else {
                    2.0 * f - 2.0
                }
            }
        }
    }
}

/// Procedural motion applied on top of keyframes. Frequencies are in Hz.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "camelCase")]
pub enum Modifier {
    /// Adds `amplitude · wave(frequency · s + phase)` per component.
    Oscillate {
        wave: Wave,
        frequency: f32,
        amplitude: Vec4,
        #[serde(default)]
        phase: f32,
    },
    /// Multiplies by a value swinging between `low` and `high`.
    Pulse {
        wave: Wave,
        frequency: f32,
        low: f32,
        high: f32,
    },
    /// Adds smooth random motion per component.
    Wiggle {
        frequency: f32,
        amplitude: Vec4,
        seed: u32,
        #[serde(default = "one")]
        octaves: u8,
    },
    /// A jolt (a camera shake, an impact): fast jitter that dies away over `settle` seconds
    /// (0 = keeps shaking).
    Shake {
        amplitude: Vec4,
        frequency: f32,
        settle: f32,
        seed: u32,
    },
}

fn one() -> u8 {
    1
}

impl Modifier {
    fn apply<T: Modulate>(&self, v: T, seconds: f64) -> T {
        match *self {
            Modifier::Oscillate {
                wave,
                frequency,
                amplitude,
                phase,
            } => {
                let w = wave.sample(frequency as f64 * seconds + phase as f64) as f32;
                v.add([
                    amplitude.x * w,
                    amplitude.y * w,
                    amplitude.z * w,
                    amplitude.w * w,
                ])
            }
            Modifier::Pulse {
                wave,
                frequency,
                low,
                high,
            } => {
                let w = (wave.sample(frequency as f64 * seconds) as f32 + 1.0) * 0.5;
                v.mul(low + (high - low) * w)
            }
            Modifier::Wiggle {
                frequency,
                amplitude,
                seed,
                octaves,
            } => {
                let comp = |c: usize| -> f32 {
                    let mut sum = 0.0;
                    let mut amp = 1.0;
                    let mut norm = 0.0;
                    for o in 0..octaves.clamp(1, 6) {
                        let f = frequency as f64 * (1u32 << o) as f64;
                        sum += amp
                            * simplex2(
                                f * seconds,
                                seed as f64 * 13.37 + c as f64 * 71.9 + o as f64 * 5.3,
                            );
                        norm += amp;
                        amp *= 0.5;
                    }
                    (sum / norm) as f32
                };
                v.add([
                    amplitude.x * comp(0),
                    amplitude.y * comp(1),
                    amplitude.z * comp(2),
                    amplitude.w * comp(3),
                ])
            }
            Modifier::Shake {
                amplitude,
                frequency,
                settle,
                seed,
            } => {
                let k = if settle > 0.0 {
                    (-seconds / settle as f64).exp()
                } else {
                    1.0
                };
                // Two octaves of noise: a jolt rather than a drift.
                let comp = |c: usize| -> f32 {
                    let y = seed as f64 * 7.13 + c as f64 * 43.1;
                    let f = frequency as f64 * seconds;
                    (k * (simplex2(f, y) * 0.7 + simplex2(f * 2.3, y + 9.0) * 0.3)) as f32
                };
                v.add([
                    amplitude.x * comp(0),
                    amplitude.y * comp(1),
                    amplitude.z * comp(2),
                    amplitude.w * comp(3),
                ])
            }
        }
    }
}

/// How modifiers act on a value type. Types without a meaningful offset ignore them.
pub trait Modulate: Sized {
    fn add(self, _d: [f32; 4]) -> Self {
        self
    }
    fn mul(self, _k: f32) -> Self {
        self
    }
}

impl Modulate for f32 {
    fn add(self, d: [f32; 4]) -> Self {
        self + d[0]
    }
    fn mul(self, k: f32) -> Self {
        self * k
    }
}

impl Modulate for Vec2 {
    fn add(self, d: [f32; 4]) -> Self {
        Vec2::new(self.x + d[0], self.y + d[1])
    }
    fn mul(self, k: f32) -> Self {
        Vec2::new(self.x * k, self.y * k)
    }
}

impl Modulate for Vec3 {
    fn add(self, d: [f32; 4]) -> Self {
        Vec3::new(self.x + d[0], self.y + d[1], self.z + d[2])
    }
    fn mul(self, k: f32) -> Self {
        Vec3::new(self.x * k, self.y * k, self.z * k)
    }
}

impl Modulate for Vec4 {
    fn add(self, d: [f32; 4]) -> Self {
        Vec4::new(self.x + d[0], self.y + d[1], self.z + d[2], self.w + d[3])
    }
    fn mul(self, k: f32) -> Self {
        Vec4::new(self.x * k, self.y * k, self.z * k, self.w * k)
    }
}

/// Colour modifiers act on RGB; alpha is kept.
impl Modulate for Color {
    fn add(self, d: [f32; 4]) -> Self {
        Color::rgba(self.r + d[0], self.g + d[1], self.b + d[2], self.a)
    }
    fn mul(self, k: f32) -> Self {
        Color::rgba(self.r * k, self.g * k, self.b * k, self.a)
    }
}

impl Modulate for Quat {}
impl Modulate for bool {}
impl Modulate for i64 {}

/// Values that can follow a smooth (Catmull-Rom) path through keyframes marked `smooth`.
pub trait Spatial: Interpolate {
    fn catmull_rom(p0: &Self, p1: &Self, p2: &Self, p3: &Self, u: f32) -> Self;
}

fn cr(p0: f32, p1: f32, p2: f32, p3: f32, u: f32) -> f32 {
    let u2 = u * u;
    let u3 = u2 * u;
    0.5 * ((2.0 * p1)
        + (-p0 + p2) * u
        + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)
}

impl Spatial for Vec2 {
    fn catmull_rom(a: &Self, b: &Self, c: &Self, d: &Self, u: f32) -> Self {
        Vec2::new(cr(a.x, b.x, c.x, d.x, u), cr(a.y, b.y, c.y, d.y, u))
    }
}

impl Spatial for Vec3 {
    fn catmull_rom(a: &Self, b: &Self, c: &Self, d: &Self, u: f32) -> Self {
        Vec3::new(
            cr(a.x, b.x, c.x, d.x, u),
            cr(a.y, b.y, c.y, d.y, u),
            cr(a.z, b.z, c.z, d.z, u),
        )
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(
    from = "RawTrack<T>",
    bound(deserialize = "T: Deserialize<'de> + Clone")
)]
pub struct Track<T> {
    /// The value when there are no keyframes.
    pub value: T,
    /// Sorted by `t`; empty means static.
    #[serde(default = "Vec::new", skip_serializing_if = "Vec::is_empty")]
    keys: Vec<Keyframe<T>>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub modifiers: Vec<Modifier>,
    /// A script computing the value each frame (P14); keys and modifiers give its `value`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub expression: Option<String>,
}

#[derive(Deserialize)]
struct RawTrack<T> {
    value: T,
    #[serde(default = "Vec::new")]
    keys: Vec<Keyframe<T>>,
    #[serde(default)]
    modifiers: Vec<Modifier>,
    #[serde(default)]
    expression: Option<String>,
}

impl<T> From<RawTrack<T>> for Track<T> {
    fn from(mut r: RawTrack<T>) -> Self {
        r.keys.retain(|k| k.t.is_finite());
        r.keys.sort_by(|a, b| a.t.total_cmp(&b.t));
        Track {
            value: r.value,
            keys: r.keys,
            modifiers: r.modifiers,
            expression: r.expression.filter(|e| !e.trim().is_empty()),
        }
    }
}

type Segment<'a, T> = (&'a Keyframe<T>, Option<&'a Keyframe<T>>, f32);

impl<T: Interpolate + Modulate> Track<T> {
    pub fn fixed(value: T) -> Self {
        Self {
            value,
            keys: Vec::new(),
            modifiers: Vec::new(),
            expression: None,
        }
    }

    pub fn keyed(keys: Vec<Keyframe<T>>) -> Self {
        let value = keys
            .first()
            .map(|k| k.value.clone())
            .expect("keyed track needs at least one keyframe");
        Track::from(RawTrack {
            value,
            keys,
            modifiers: Vec::new(),
            expression: None,
        })
    }

    pub fn with_modifier(mut self, m: Modifier) -> Self {
        self.modifiers.push(m);
        self
    }

    pub fn is_animated(&self) -> bool {
        !self.keys.is_empty() || !self.modifiers.is_empty() || self.expression.is_some()
    }

    /// Applies `f` to the static value and to every keyframe's value.
    pub fn map_values(&mut self, f: impl Fn(T) -> T)
    where
        T: Clone,
    {
        self.value = f(self.value.clone());
        for k in &mut self.keys {
            k.value = f(k.value.clone());
        }
    }

    pub fn keys(&self) -> &[Keyframe<T>] {
        &self.keys
    }

    /// Keyframe evaluation only, without modifiers.
    pub fn keyframed(&self, p: f64) -> T {
        let Some((before, after, u)) = self.segment(p) else {
            return self.value.clone();
        };
        match after {
            None => before.value.clone(),
            Some(after) => T::interpolate(&before.value, &after.value, u),
        }
    }

    /// Full evaluation: keyframes, then modifiers in order.
    pub fn sample(&self, ctx: EvalCtx) -> T {
        let mut v = self.keyframed(ctx.p);
        for m in &self.modifiers {
            v = m.apply(v, ctx.seconds);
        }
        v
    }

    /// `(before, after, eased u)`; `after` is `None` when holding at either end.
    fn segment(&self, p: f64) -> Option<Segment<'_, T>> {
        let n = self.keys.len();
        if n == 0 {
            return None;
        }
        let idx = self.keys.partition_point(|k| k.t <= p);
        if idx == 0 {
            return Some((&self.keys[0], None, 0.0));
        }
        if idx == n {
            return Some((&self.keys[n - 1], None, 0.0));
        }
        let (b, a) = (&self.keys[idx - 1], &self.keys[idx]);
        let u = a.easing.apply(((p - b.t) / (a.t - b.t)) as f32);
        Some((b, Some(a), u))
    }

    /// Index of a keyframe within `tolerance` of `p` (half a frame, in lifespan units).
    pub fn key_near(&self, p: f64, tolerance: f64) -> Option<usize> {
        self.keys
            .iter()
            .enumerate()
            .filter(|(_, k)| (k.t - p).abs() <= tolerance)
            .min_by(|a, b| (a.1.t - p).abs().total_cmp(&(b.1.t - p).abs()))
            .map(|(i, _)| i)
    }

    /// Sets the value at `p`: replaces a static value, updates the keyframe near `p`, or inserts one.
    pub fn set_at(&mut self, p: f64, tolerance: f64, value: T) {
        if self.keys.is_empty() {
            self.value = value;
            return;
        }
        match self.key_near(p, tolerance) {
            Some(i) => self.keys[i].value = value,
            None => {
                self.insert(Keyframe::new(p, value));
            }
        }
    }

    /// Adds a keyframe at `p` holding the current value (turning a static track into a keyed one).
    pub fn add_key(&mut self, p: f64, tolerance: f64) {
        if self.key_near(p, tolerance).is_some() {
            return;
        }
        let v = self.keyframed(p);
        self.insert(Keyframe::new(p, v));
    }

    /// Removes the keyframe near `p`. Removing the last one makes the track static at its value.
    pub fn remove_key(&mut self, p: f64, tolerance: f64) -> bool {
        let Some(i) = self.key_near(p, tolerance) else {
            return false;
        };
        let k = self.keys.remove(i);
        if self.keys.is_empty() {
            self.value = k.value;
        }
        true
    }

    pub fn set_easing(&mut self, index: usize, easing: Easing) {
        if let Some(k) = self.keys.get_mut(index) {
            k.easing = easing;
        }
    }

    /// Moves keyframe `index` to time `t`, keeping the list sorted. Returns its new index.
    pub fn move_key(&mut self, index: usize, t: f64) -> usize {
        let mut k = self.keys.remove(index);
        k.t = t;
        self.insert(k)
    }

    /// Remaps every keyframe time (used when trimming keeps keys fixed on the timeline).
    pub fn retime(&mut self, f: impl Fn(f64) -> f64) {
        for k in &mut self.keys {
            k.t = f(k.t);
        }
        self.keys.sort_by(|a, b| a.t.total_cmp(&b.t));
    }

    /// Drops all keyframes, keeping the value at `p` as the static value.
    pub fn clear_keys(&mut self, p: f64) {
        self.value = self.keyframed(p);
        self.keys.clear();
    }

    fn insert(&mut self, k: Keyframe<T>) -> usize {
        let i = self.keys.partition_point(|x| x.t <= k.t);
        self.keys.insert(i, k);
        i
    }
}

impl<T: Spatial + Modulate> Track<T> {
    /// Like [`sample`](Self::sample), but segments touching a `smooth` keyframe follow a
    /// Catmull-Rom curve through neighbouring keys, so motion paths have no corners.
    pub fn sample_spatial(&self, ctx: EvalCtx) -> T {
        let mut v = self.keyframed_spatial(ctx.p);
        for m in &self.modifiers {
            v = m.apply(v, ctx.seconds);
        }
        v
    }

    pub fn keyframed_spatial(&self, p: f64) -> T {
        let n = self.keys.len();
        let idx = self.keys.partition_point(|k| k.t <= p);
        if n < 2 || idx == 0 || idx == n {
            return self.keyframed(p);
        }
        let (b, a) = (&self.keys[idx - 1], &self.keys[idx]);
        if !(b.smooth || a.smooth) {
            return self.keyframed(p);
        }
        let u = a.easing.apply(((p - b.t) / (a.t - b.t)) as f32);
        let p0 = if idx >= 2 {
            &self.keys[idx - 2].value
        } else {
            &b.value
        };
        let p3 = if idx + 1 < n {
            &self.keys[idx + 1].value
        } else {
            &a.value
        };
        T::catmull_rom(p0, &b.value, &a.value, p3, u)
    }
}

impl<T: Default + Interpolate + Modulate> Default for Track<T> {
    fn default() -> Self {
        Track::fixed(T::default())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ramp() -> Track<f32> {
        Track::keyed(vec![
            Keyframe::new(0.0, 0.0),
            Keyframe::new(0.5, 10.0),
            Keyframe::new(1.0, 0.0).eased(Easing::Hold),
        ])
    }

    #[test]
    fn holds_outside_and_interpolates_inside() {
        let t = ramp();
        assert_eq!(t.keyframed(-1.0), 0.0);
        assert_eq!(t.keyframed(0.25), 5.0);
        assert_eq!(t.keyframed(0.5), 10.0);
        // The last segment uses the arriving key's Hold easing.
        assert_eq!(t.keyframed(0.99), 10.0);
        assert_eq!(t.keyframed(1.0), 0.0);
        assert_eq!(t.keyframed(7.0), 0.0);
    }

    #[test]
    fn static_track_and_editing() {
        let mut t = Track::fixed(3.0f32);
        assert_eq!(t.keyframed(0.4), 3.0);
        t.set_at(0.4, 0.01, 4.0);
        assert_eq!(t.value, 4.0);
        assert!(!t.is_animated());
        t.add_key(0.0, 0.01);
        t.add_key(1.0, 0.01);
        t.set_at(1.0, 0.01, 8.0);
        assert_eq!(t.keyframed(0.5), 6.0);
        t.set_at(0.505, 0.01, 1.0);
        assert_eq!(t.keys().len(), 3);
        t.set_at(0.5, 0.01, 2.0);
        assert_eq!(
            t.keys().len(),
            3,
            "within tolerance updates instead of inserting"
        );
        assert!(t.remove_key(0.0, 0.01));
        assert!(t.remove_key(0.505, 0.01));
        assert!(t.remove_key(1.0, 0.01));
        assert_eq!(t.value, 8.0);
        assert!(!t.is_animated());
    }

    #[test]
    fn move_and_retime_keep_order() {
        let mut t = ramp();
        let i = t.move_key(0, 0.75);
        assert_eq!(i, 1);
        assert!(t.keys().windows(2).all(|w| w[0].t <= w[1].t));
        t.retime(|p| 1.0 - p);
        assert!(t.keys().windows(2).all(|w| w[0].t <= w[1].t));
    }

    #[test]
    fn modifiers_apply_after_keys() {
        let t = Track::fixed(1.0f32).with_modifier(Modifier::Oscillate {
            wave: Wave::Sine,
            frequency: 1.0,
            amplitude: Vec4::new(2.0, 0.0, 0.0, 0.0),
            phase: 0.0,
        });
        assert!((t.sample(EvalCtx::new(0.0, 0.25)) - 3.0).abs() < 1e-5);
        assert_eq!(t.keyframed(0.0), 1.0);
        let pulse = Track::fixed(10.0f32).with_modifier(Modifier::Pulse {
            wave: Wave::Square,
            frequency: 1.0,
            low: 0.5,
            high: 1.0,
        });
        assert_eq!(pulse.sample(EvalCtx::new(0.0, 0.1)), 10.0);
        assert_eq!(pulse.sample(EvalCtx::new(0.0, 0.6)), 5.0);
    }

    #[test]
    fn wiggle_is_deterministic_and_bounded() {
        let shake = Track::fixed(0.0f32).with_modifier(Modifier::Shake {
            amplitude: Vec4::new(40.0, 0.0, 0.0, 0.0),
            frequency: 15.0,
            settle: 0.25,
            seed: 3,
        });
        let early: f32 = (0..20)
            .map(|i| shake.sample(EvalCtx::new(0.0, i as f64 * 0.01)).abs())
            .fold(0.0, f32::max);
        let late = shake.sample(EvalCtx::new(0.0, 3.0)).abs();
        assert!(early > 5.0 && early <= 40.0, "{early}");
        assert!(late < 0.01, "settles: {late}");
        let t = Track::fixed(Vec2::ZERO).with_modifier(Modifier::Wiggle {
            frequency: 2.0,
            amplitude: Vec4::new(50.0, 50.0, 0.0, 0.0),
            seed: 3,
            octaves: 2,
        });
        let a = t.sample(EvalCtx::new(0.0, 1.3));
        assert_eq!(a, t.sample(EvalCtx::new(0.0, 1.3)));
        for i in 0..200 {
            let v = t.sample(EvalCtx::new(0.0, i as f64 * 0.05));
            assert!(v.x.abs() <= 50.0 && v.y.abs() <= 50.0);
        }
    }

    #[test]
    fn colour_modifier_keeps_alpha() {
        let t = Track::fixed(Color::rgba(0.5, 0.5, 0.5, 0.3)).with_modifier(Modifier::Pulse {
            wave: Wave::Square,
            frequency: 1.0,
            low: 0.0,
            high: 0.0,
        });
        assert_eq!(t.sample(EvalCtx::new(0.0, 0.1)).a, 0.3);
    }

    #[test]
    fn smooth_path_passes_through_keys_without_corners() {
        let mut keys = vec![
            Keyframe::new(0.0, Vec2::new(0.0, 0.0)),
            Keyframe::new(0.5, Vec2::new(100.0, 0.0)),
            Keyframe::new(1.0, Vec2::new(100.0, 100.0)),
        ];
        keys[1].smooth = true;
        let t = Track::keyed(keys);
        assert_eq!(t.keyframed_spatial(0.5), Vec2::new(100.0, 0.0));
        // Linear would keep y at 0 before the corner; the curve already bends toward the next key.
        assert!(t.keyframed_spatial(0.45).y < 0.0 || t.keyframed_spatial(0.55).x > 100.0);
    }

    #[test]
    fn serde_sorts_and_skips_defaults() {
        let json = r#"{"value":0.0,"keys":[{"t":1.0,"value":5.0},{"t":0.0,"value":1.0,"easing":{"type":"hold"}}]}"#;
        let t: Track<f32> = serde_json::from_str(json).unwrap();
        assert_eq!(t.keys()[0].t, 0.0);
        assert_eq!(
            serde_json::to_string(&Track::fixed(2.0f32)).unwrap(),
            r#"{"value":2.0}"#
        );
    }
}
