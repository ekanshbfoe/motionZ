//! The "range" Gold's repeat and text effects share: every copy (or letter, word, line) gets an
//! amount 0..1 from its place in the order, the Start/End/Phase window, a window shape, overlap,
//! easing and an optional seeded shuffle. Reproduces `RepeatEasingKt.repeatWithEasing` and the
//! text renderer's copy of it (see `analysis/gold-motion-7.0.2/native-effects.md`).

use mz_model::Easing;

/// The window shape across the order.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Shape {
    Ramp,
    Square,
    Smooth,
    Triangle,
}

impl Shape {
    /// The repeat effects' numbering: Ramp, Square, Smooth, Triangle.
    pub(crate) fn repeat(v: i32) -> Shape {
        match v {
            1 => Shape::Square,
            2 => Shape::Smooth,
            3 => Shape::Triangle,
            _ => Shape::Ramp,
        }
    }

    /// The text effects' numbering: Square, Smooth, Triangle, Ramp.
    pub(crate) fn text(v: i32) -> Shape {
        match v {
            1 => Shape::Smooth,
            2 => Shape::Triangle,
            3 => Shape::Ramp,
            _ => Shape::Square,
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Stagger {
    pub(crate) start: f32,
    pub(crate) end: f32,
    pub(crate) phase: f32,
    pub(crate) ease_in: f32,
    pub(crate) ease_out: f32,
    /// The Overlap setting (0 = none).
    pub(crate) overlap: f32,
    pub(crate) shape: Shape,
    pub(crate) invert: bool,
    /// The shuffle seed when Random Order is on (Gold's `java.util.Random` seed).
    pub(crate) shuffle: Option<i64>,
}

impl Default for Stagger {
    fn default() -> Self {
        Stagger {
            start: 0.0,
            end: 1.0,
            phase: 0.0,
            ease_in: 0.0,
            ease_out: 0.0,
            overlap: 0.0,
            shape: Shape::Ramp,
            invert: false,
            shuffle: None,
        }
    }
}

/// Gold's shuffle seed for the Seed setting: computed in single precision as the app does
/// (`multiplier` differs between the repeat and text effects).
pub(crate) fn shuffle_seed(seed: f32, multiplier: i64) -> i64 {
    (15_234_322.0f32 + multiplier as f32 * seed) as i64
}

/// The repeat effects' seed multiplier.
pub(crate) const REPEAT_SEED: i64 = 35_432_882_176;
/// The text effects' seed multiplier.
pub(crate) const TEXT_SEED: i64 = 35_432_883_143;

impl Stagger {
    /// The amount for each of `n` items, in their natural order.
    pub(crate) fn amounts(&self, n: usize) -> Vec<f32> {
        if n == 0 {
            return Vec::new();
        }
        let ov = self.overlap + 1.0;
        let span = n as f32 + 2.0 * ov - 1.0;
        let unit = 1.0 / span;
        let order: Vec<usize> = match self.shuffle {
            Some(seed) => shuffled(n, seed),
            None => (0..n).collect(),
        };
        let (start, end) = (self.start, self.end);
        let easing = (self.ease_in != 0.0 || self.ease_out != 0.0).then(|| Easing::CubicBezier {
            x1: (self.ease_in / 2.0).clamp(0.0, 1.0),
            y1: (-self.ease_in / 2.0).max(0.0),
            x2: (1.0 - (self.ease_out / 2.0).max(0.0)).max(0.0),
            y2: 1.0 - (-self.ease_out / 2.0).max(0.0),
        });
        order
            .iter()
            .map(|&slot| {
                let pos = (slot as f32 + ov) / span + self.phase;
                let width = unit * ov;
                let centre = pos + width / 2.0;
                let inside = |x: f32| x >= start && x <= end;
                let along = |x: f32| (x - start) / (end - start);
                let v = match self.shape {
                    Shape::Square => {
                        let a = ((pos - start) / width).clamp(0.0, 1.0);
                        let b = ((end - pos) / width).clamp(0.0, 1.0);
                        if start < end {
                            a.min(b)
                        } else {
                            1.0 - a.max(b)
                        }
                    }
                    Shape::Smooth if inside(centre) => {
                        let x = ((along(centre) - 0.5) * 2.0 * std::f32::consts::PI) as f64;
                        (-(x * x) / 2.0).exp() as f32
                    }
                    Shape::Triangle if inside(centre) => {
                        let x = along(centre);
                        if x < 0.5 {
                            x * 2.0
                        } else {
                            (1.0 - x) * 2.0
                        }
                    }
                    Shape::Smooth | Shape::Triangle => 0.0,
                    Shape::Ramp => {
                        let w = (end - start).clamp(0.0, 1.0);
                        if w > 0.0 {
                            (centre - start) / w
                        } else if centre >= start {
                            1.0
                        } else {
                            0.0
                        }
                    }
                };
                let v = match &easing {
                    Some(e) => e.apply(v.clamp(0.0, 1.0)),
                    None => v,
                };
                let v = if self.invert { 1.0 - v } else { v };
                if v.is_finite() {
                    v.clamp(0.0, 1.0)
                } else {
                    0.0
                }
            })
            .collect()
    }
}

/// `java.util.Random`, for orders that match Gold's shuffles.
struct JavaRandom(u64);

impl JavaRandom {
    const MUL: u64 = 0x5_DEEC_E66D;
    const MASK: u64 = (1 << 48) - 1;

    fn new(seed: i64) -> Self {
        JavaRandom((seed as u64 ^ Self::MUL) & Self::MASK)
    }

    fn next(&mut self, bits: u32) -> i32 {
        self.0 = (self.0.wrapping_mul(Self::MUL).wrapping_add(0xB)) & Self::MASK;
        (self.0 >> (48 - bits)) as i32
    }

    fn next_int(&mut self, bound: i32) -> i32 {
        let mut r = self.next(31);
        let m = bound - 1;
        if bound & m == 0 {
            return ((bound as i64 * r as i64) >> 31) as i32;
        }
        let mut u = r;
        loop {
            r = u % bound;
            if u.wrapping_sub(r).wrapping_add(m) >= 0 {
                return r;
            }
            u = self.next(31);
        }
    }
}

/// `(0 until n).shuffled(java.util.Random(seed))`: `Collections.shuffle` swapping from the end.
pub(crate) fn shuffled(n: usize, seed: i64) -> Vec<usize> {
    let mut v: Vec<usize> = (0..n).collect();
    let mut rnd = JavaRandom::new(seed);
    for i in (2..=n).rev() {
        let j = rnd.next_int(i as i32) as usize;
        v.swap(i - 1, j);
    }
    v
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn java_random_matches_the_jdk() {
        // Values from the JDK: new Random(42).nextInt(10) three times, new Random(0).nextInt(16),
        // Collections.shuffle(0..9, new Random(7)) and Gold's seed for Seed = 1.
        let mut r = JavaRandom::new(42);
        assert_eq!([r.next_int(10), r.next_int(10), r.next_int(10)], [0, 3, 8]);
        assert_eq!(JavaRandom::new(0).next_int(16), 11);
        assert_eq!(shuffled(10, 7), [0, 1, 9, 3, 7, 4, 8, 5, 2, 6]);
        assert_eq!(shuffle_seed(1.0, REPEAT_SEED), 35_448_115_200);
    }

    #[test]
    fn ramp_rises_across_the_copies() {
        let a = Stagger::default().amounts(5);
        // Copy k sits at (k + 1.5) / 6 with no overlap.
        for (k, v) in a.iter().enumerate() {
            assert!((v - (k as f32 + 1.5) / 6.0).abs() < 1e-5, "{a:?}");
        }
        let inv = Stagger {
            invert: true,
            ..Default::default()
        }
        .amounts(5);
        assert!((inv[0] - 0.75).abs() < 1e-5);
    }

    #[test]
    fn shapes_window_the_order() {
        let sq = Stagger {
            shape: Shape::Square,
            start: 0.0,
            end: 0.5,
            ..Default::default()
        }
        .amounts(10);
        assert_eq!(sq[0], 1.0);
        assert_eq!(sq[9], 0.0);
        let smooth = Stagger {
            shape: Shape::Smooth,
            ..Default::default()
        }
        .amounts(11);
        assert!(smooth[5] > 0.9 && smooth[0] < smooth[5] && smooth[10] < smooth[5]);
        let tri = Stagger {
            shape: Shape::Triangle,
            ..Default::default()
        }
        .amounts(11);
        assert!(tri[5] > 0.9 && tri[0] < 0.3);
        let eased = Stagger {
            ease_in: 1.0,
            ..Default::default()
        }
        .amounts(5);
        let plain = Stagger::default().amounts(5);
        assert!(eased[1] < plain[1]);
        let shuffledv = Stagger {
            shuffle: Some(shuffle_seed(1.0, REPEAT_SEED)),
            ..Default::default()
        }
        .amounts(8);
        let mut a = shuffledv.clone();
        let mut b = Stagger::default().amounts(8);
        a.sort_by(f32::total_cmp);
        b.sort_by(f32::total_cmp);
        assert_eq!(a, b);
        assert_ne!(shuffledv, Stagger::default().amounts(8));
    }
}
