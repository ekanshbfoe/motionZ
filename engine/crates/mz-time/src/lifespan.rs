use serde::{Deserialize, Serialize};

use crate::Ms;

/// An element's time span on its parent timeline, `[start, end)` in milliseconds.
///
/// Keyframes are stored as a *fraction* of the lifespan (0 = start, 1 = end, values outside are
/// allowed), so trimming or moving a clip never moves its keyframes relative to its content
/// (spec 06 §2).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Lifespan {
    pub start: Ms,
    pub end: Ms,
}

impl Lifespan {
    pub const fn new(start: Ms, end: Ms) -> Self {
        Self { start, end }
    }

    pub const fn duration(self) -> Ms {
        self.end - self.start
    }

    pub const fn contains(self, t: Ms) -> bool {
        t >= self.start && t < self.end
    }

    /// Timeline time → lifespan fraction. A zero-length lifespan maps everything to 0.
    pub fn fraction(self, t: Ms) -> f64 {
        let d = self.duration();
        if d == 0 {
            0.0
        } else {
            (t - self.start) as f64 / d as f64
        }
    }

    /// Fractional timeline time, for sub-millisecond evaluation (motion blur, retimed nests).
    pub fn fraction_f(self, t: f64) -> f64 {
        let d = self.duration();
        if d == 0 {
            0.0
        } else {
            (t - self.start as f64) / d as f64
        }
    }

    /// Lifespan fraction → timeline time, rounded to the nearest millisecond.
    pub fn time_at(self, p: f64) -> Ms {
        self.start + (self.duration() as f64 * p).round() as Ms
    }
}

/// The used part of a media item: `[in_point, out_point)` in media milliseconds, optionally looped.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct MediaRange {
    pub in_point: Ms,
    pub out_point: Ms,
    pub looped: bool,
}

/// Media time shown at timeline time `t` for a constant-speed clip (spec 06 §6):
/// `in + d` without looping (held at the out point), `in + d mod len` with looping, where
/// `d = min(t, end) - start`. Times before the clip start map to the in point.
pub fn media_time(span: Lifespan, media: MediaRange, t: Ms) -> Ms {
    let len = media.out_point - media.in_point;
    if len <= 0 {
        return media.in_point;
    }
    let d = (t.min(span.end) - span.start).max(0);
    if media.looped {
        media.in_point + d.rem_euclid(len)
    } else {
        // `out_point` is exclusive: hold the last media millisecond.
        media.in_point + d.min(len - 1)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    #[test]
    fn fraction_and_back() {
        let l = Lifespan::new(1000, 3000);
        assert_eq!(l.fraction(1000), 0.0);
        assert_eq!(l.fraction(2000), 0.5);
        assert_eq!(l.fraction(4000), 1.5);
        assert_eq!(l.time_at(0.25), 1500);
        assert_eq!(Lifespan::new(5, 5).fraction(9), 0.0);
        assert!(l.contains(1000) && !l.contains(3000));
    }

    #[test]
    fn media_time_holds_or_loops() {
        let span = Lifespan::new(1000, 6000);
        let hold = MediaRange {
            in_point: 200,
            out_point: 1200,
            looped: false,
        };
        assert_eq!(media_time(span, hold, 500), 200);
        assert_eq!(media_time(span, hold, 1500), 700);
        assert_eq!(media_time(span, hold, 5000), 1199);
        let looped = MediaRange {
            looped: true,
            ..hold
        };
        assert_eq!(media_time(span, looped, 2000), 200);
        assert_eq!(media_time(span, looped, 2500), 700);
        assert_eq!(media_time(span, looped, 9000), 200);
    }

    proptest! {
        #[test]
        fn time_at_inverts_fraction(start in -100_000i64..100_000, len in 1i64..1_000_000, off in -1000i64..2_000_000) {
            let l = Lifespan::new(start, start + len);
            let t = start + off;
            prop_assert_eq!(l.time_at(l.fraction(t)), t);
        }

        #[test]
        fn media_time_stays_in_range(start in 0i64..10_000, dur in 1i64..10_000, inp in 0i64..5000, len in 1i64..5000, looped: bool, t in -1000i64..30_000) {
            let m = MediaRange { in_point: inp, out_point: inp + len, looped };
            let v = media_time(Lifespan::new(start, start + dur), m, t);
            prop_assert!(v >= inp && v < inp + len);
        }
    }
}
