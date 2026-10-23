use serde::{Deserialize, Serialize};

use crate::Ms;

/// An exact frame rate of `num / den` frames per second.
///
/// Frame `n` covers timeline milliseconds `[frame_start(n), frame_start(n + 1))`. Frame starts
/// round **up** to whole milliseconds, so `frame_at(frame_start(n)) == n` for every `n`, which a
/// floor-rounded start (the original app's `n·100000/fphs`) does not guarantee at 29.97 fps.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(try_from = "RawFrameRate", into = "RawFrameRate")]
pub struct FrameRate {
    num: u32,
    den: u32,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum FrameRateError {
    Zero,
    TooHigh,
}

impl std::fmt::Display for FrameRateError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            FrameRateError::Zero => {
                f.write_str("frame rate numerator and denominator must be non-zero")
            }
            FrameRateError::TooHigh => f.write_str("frame rate must be at most 1000 fps"),
        }
    }
}

impl std::error::Error for FrameRateError {}

#[derive(Serialize, Deserialize)]
struct RawFrameRate {
    num: u32,
    den: u32,
}

impl TryFrom<RawFrameRate> for FrameRate {
    type Error = FrameRateError;
    fn try_from(r: RawFrameRate) -> Result<Self, Self::Error> {
        FrameRate::new(r.num, r.den)
    }
}

impl From<FrameRate> for RawFrameRate {
    fn from(f: FrameRate) -> Self {
        RawFrameRate {
            num: f.num,
            den: f.den,
        }
    }
}

const fn gcd(mut a: u32, mut b: u32) -> u32 {
    while b != 0 {
        let t = a % b;
        a = b;
        b = t;
    }
    a
}

const fn div_floor(a: i128, b: i128) -> i128 {
    let q = a / b;
    if (a % b != 0) && ((a < 0) != (b < 0)) {
        q - 1
    } else {
        q
    }
}

const fn div_ceil(a: i128, b: i128) -> i128 {
    -div_floor(-a, b)
}

impl FrameRate {
    pub const FPS_23_976: FrameRate = FrameRate {
        num: 24000,
        den: 1001,
    };
    pub const FPS_24: FrameRate = FrameRate { num: 24, den: 1 };
    pub const FPS_25: FrameRate = FrameRate { num: 25, den: 1 };
    pub const FPS_29_97: FrameRate = FrameRate {
        num: 30000,
        den: 1001,
    };
    pub const FPS_30: FrameRate = FrameRate { num: 30, den: 1 };
    pub const FPS_50: FrameRate = FrameRate { num: 50, den: 1 };
    pub const FPS_59_94: FrameRate = FrameRate {
        num: 60000,
        den: 1001,
    };
    pub const FPS_60: FrameRate = FrameRate { num: 60, den: 1 };
    pub const FPS_120: FrameRate = FrameRate { num: 120, den: 1 };

    /// `num / den` frames per second, reduced to lowest terms. At most 1000 fps.
    pub fn new(num: u32, den: u32) -> Result<Self, FrameRateError> {
        if num == 0 || den == 0 {
            return Err(FrameRateError::Zero);
        }
        if num as u64 > 1000 * den as u64 {
            return Err(FrameRateError::TooHigh);
        }
        let g = gcd(num, den);
        Ok(FrameRate {
            num: num / g,
            den: den / g,
        })
    }

    /// From frames per hundred seconds (fps × 100), the unit the original app stores.
    pub fn from_fphs(fphs: u32) -> Result<Self, FrameRateError> {
        Self::new(fphs, 100)
    }

    /// The nearest common broadcast rate when `fps` is within 0.01 of one, else `fps` to 1/100.
    pub fn from_f64(fps: f64) -> Result<Self, FrameRateError> {
        const KNOWN: [FrameRate; 9] = [
            FrameRate::FPS_23_976,
            FrameRate::FPS_24,
            FrameRate::FPS_25,
            FrameRate::FPS_29_97,
            FrameRate::FPS_30,
            FrameRate::FPS_50,
            FrameRate::FPS_59_94,
            FrameRate::FPS_60,
            FrameRate::FPS_120,
        ];
        if !fps.is_finite() || fps <= 0.0 {
            return Err(FrameRateError::Zero);
        }
        if let Some(k) = KNOWN.iter().find(|k| (k.as_f64() - fps).abs() < 0.01) {
            return Ok(*k);
        }
        let hundredths = (fps * 100.0).round();
        if hundredths < 1.0 {
            return Err(FrameRateError::Zero);
        }
        if hundredths > 100_000.0 {
            return Err(FrameRateError::TooHigh);
        }
        Self::new(hundredths as u32, 100)
    }

    pub const fn num(self) -> u32 {
        self.num
    }

    pub const fn den(self) -> u32 {
        self.den
    }

    pub fn as_f64(self) -> f64 {
        self.num as f64 / self.den as f64
    }

    /// The frame showing at timeline time `t`: `floor(t · fps / 1000)`.
    pub const fn frame_at(self, t: Ms) -> i64 {
        div_floor(t as i128 * self.num as i128, 1000 * self.den as i128) as i64
    }

    /// The first whole millisecond inside frame `n`: `ceil(n · 1000 / fps)`.
    pub const fn frame_start(self, n: i64) -> Ms {
        div_ceil(n as i128 * 1000 * self.den as i128, self.num as i128) as Ms
    }

    /// The last whole millisecond inside frame `n`.
    pub const fn frame_end(self, n: i64) -> Ms {
        self.frame_start(n + 1) - 1
    }

    /// Snaps `t` back to the start of its frame.
    pub const fn snap_to_frame_start(self, t: Ms) -> Ms {
        self.frame_start(self.frame_at(t))
    }

    /// Number of frames shown in `[0, duration)`: frames 0 through the frame at `duration - 1`.
    /// Export renders exactly these, so it never emits a frame the millisecond timeline cannot show.
    pub const fn frame_count(self, duration: Ms) -> i64 {
        if duration <= 0 {
            return 0;
        }
        self.frame_at(duration - 1) + 1
    }

    /// Exact presentation timestamp of frame `n` in nanoseconds, rounded to nearest.
    pub const fn frame_pts_ns(self, n: i64) -> i64 {
        let numer = n as i128 * 1_000_000_000 * self.den as i128;
        div_floor(2 * numer + self.num as i128, 2 * self.num as i128) as i64
    }

    /// The frame nearest to presentation timestamp `ns` (tolerates encoder and decoder jitter).
    pub const fn frame_at_pts_ns(self, ns: i64) -> i64 {
        let d = 1_000_000_000 * self.den as i128;
        div_floor(2 * ns as i128 * self.num as i128 + d, 2 * d) as i64
    }

    /// Duration of one frame in nanoseconds (rounded to nearest).
    pub const fn frame_duration_ns(self) -> i64 {
        self.frame_pts_ns(1)
    }
}

impl std::fmt::Display for FrameRate {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        if self.den == 1 {
            write!(f, "{}", self.num)
        } else {
            let s = format!("{:.3}", self.as_f64());
            f.write_str(s.trim_end_matches('0').trim_end_matches('.'))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    #[test]
    fn reduces_and_validates() {
        assert_eq!(FrameRate::new(60, 2).unwrap(), FrameRate::FPS_30);
        assert_eq!(
            FrameRate::from_fphs(2997).unwrap(),
            FrameRate::new(2997, 100).unwrap()
        );
        assert_eq!(FrameRate::new(0, 1), Err(FrameRateError::Zero));
        assert_eq!(FrameRate::new(1001, 1), Err(FrameRateError::TooHigh));
        assert_eq!(FrameRate::from_f64(29.97).unwrap(), FrameRate::FPS_29_97);
        assert_eq!(
            FrameRate::from_f64(12.5).unwrap(),
            FrameRate::new(25, 2).unwrap()
        );
    }

    #[test]
    fn thirty_fps_frames() {
        let f = FrameRate::FPS_30;
        assert_eq!(f.frame_at(0), 0);
        assert_eq!(f.frame_at(33), 0);
        assert_eq!(f.frame_at(34), 1);
        assert_eq!(f.frame_start(1), 34);
        assert_eq!(f.frame_end(0), 33);
        assert_eq!(f.frame_start(30), 1000);
        assert_eq!(f.frame_count(1000), 30);
        assert_eq!(f.frame_count(1001), 31);
        assert_eq!(f.frame_pts_ns(1), 33_333_333);
        assert_eq!(f.frame_pts_ns(2), 66_666_667);
    }

    #[test]
    fn ntsc_round_trip_where_floor_start_fails() {
        let f = FrameRate::FPS_29_97;
        // 1 frame = 33.3667 ms: a floor-rounded start (33) would land in frame 0.
        assert_eq!(f.frame_start(1), 34);
        assert_eq!(f.frame_at(34), 1);
        assert_eq!(f.frame_at(33), 0);
    }

    #[test]
    fn negative_times_floor() {
        let f = FrameRate::FPS_30;
        assert_eq!(f.frame_at(-1), -1);
        assert_eq!(f.frame_start(-1), -33);
    }

    #[test]
    fn display() {
        assert_eq!(FrameRate::FPS_30.to_string(), "30");
        assert_eq!(FrameRate::FPS_29_97.to_string(), "29.97");
        assert_eq!(FrameRate::FPS_23_976.to_string(), "23.976");
    }

    #[test]
    fn deserialization_validates() {
        assert!(FrameRate::try_from(RawFrameRate { num: 0, den: 1 }).is_err());
        assert_eq!(
            FrameRate::try_from(RawFrameRate { num: 48, den: 2 }),
            Ok(FrameRate::FPS_24)
        );
    }

    fn rates() -> impl Strategy<Value = FrameRate> {
        prop_oneof![
            Just(FrameRate::FPS_23_976),
            Just(FrameRate::FPS_24),
            Just(FrameRate::FPS_25),
            Just(FrameRate::FPS_29_97),
            Just(FrameRate::FPS_30),
            Just(FrameRate::FPS_59_94),
            Just(FrameRate::FPS_60),
            Just(FrameRate::FPS_120),
            (1u32..=100_000, 1u32..=1001)
                .prop_filter_map("valid", |(n, d)| FrameRate::new(n, d).ok()),
        ]
    }

    proptest! {
        #[test]
        fn frame_start_round_trips(f in rates(), n in -1_000_000i64..10_000_000) {
            let s = f.frame_start(n);
            prop_assert_eq!(f.frame_at(s), n);
            prop_assert_eq!(f.frame_at(s - 1), n - 1);
            prop_assert!(f.frame_end(n) >= s - 1);
        }

        #[test]
        fn frame_at_is_monotonic(f in rates(), t in -10_000_000i64..100_000_000) {
            prop_assert!(f.frame_at(t) <= f.frame_at(t + 1));
            prop_assert!(f.frame_at(t + 1) - f.frame_at(t) <= 1 || f.as_f64() > 1000.0);
        }

        #[test]
        fn pts_round_trips(f in rates(), n in -1_000_000i64..10_000_000, jitter in -1000i64..1000) {
            let pts = f.frame_pts_ns(n);
            prop_assert_eq!(f.frame_at_pts_ns(pts), n);
            // Sub-microsecond jitter never changes the frame.
            prop_assert_eq!(f.frame_at_pts_ns(pts + jitter), n);
        }

        #[test]
        fn frame_count_matches_visible_frames(f in rates(), d in 1i64..10_000_000) {
            let c = f.frame_count(d);
            prop_assert_eq!(f.frame_at(d - 1), c - 1);
            prop_assert!(f.frame_start(c) >= d);
        }
    }
}
