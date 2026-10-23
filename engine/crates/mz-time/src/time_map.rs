//! Speed ramps (spec 06 §8).
//!
//! A clip's speed is given at points in **source** time; between points the speed changes
//! linearly in **timeline** time (constant acceleration). Source time is therefore the integral
//! of speed: quadratic within a segment. [`TimeMap`] precomputes the segments so both directions
//! (timeline → source for rendering, source → timeline for placing keyframes and trimming) are
//! exact, monotonic and O(log n).
//!
//! Eased (non-linear) speed curves are handled by the caller sampling them into more points.

/// Speeds are clamped to at least this, so the map stays strictly increasing and invertible.
pub const MIN_SPEED: f64 = 0.001;

/// Playback speed `speed` at source offset `source` (seconds, relative to the media start).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SpeedPoint {
    pub source: f64,
    pub speed: f64,
}

#[derive(Clone, Copy, Debug, PartialEq)]
struct Segment {
    t0: f64,
    s0: f64,
    v0: f64,
    /// Acceleration in speed per timeline second.
    a: f64,
    t1: f64,
    s1: f64,
}

impl Segment {
    fn source_at(&self, t: f64) -> f64 {
        let tau = t - self.t0;
        self.s0 + self.v0 * tau + 0.5 * self.a * tau * tau
    }

    fn timeline_at(&self, s: f64) -> f64 {
        let ds = s - self.s0;
        let disc = (self.v0 * self.v0 + 2.0 * self.a * ds).max(0.0);
        // Rationalised root: stable for a → 0 and avoids cancellation.
        self.t0 + 2.0 * ds / (self.v0 + disc.sqrt())
    }

    fn speed_at(&self, t: f64) -> f64 {
        self.v0 + self.a * (t - self.t0)
    }
}

/// A monotonic, invertible map between timeline offset and source time for one clip.
///
/// Timeline offset 0 corresponds to `in_source`, the clip's in point in source time.
#[derive(Clone, Debug, PartialEq)]
pub struct TimeMap {
    segments: Vec<Segment>,
    first: SpeedPoint,
    last: SpeedPoint,
    /// Timeline offset of the first speed point.
    t_first: f64,
    t_last: f64,
}

impl TimeMap {
    pub fn constant(speed: f64, in_source: f64) -> Self {
        Self::new(
            &[SpeedPoint {
                source: in_source,
                speed,
            }],
            in_source,
        )
    }

    /// Builds the map from speed points (any order; duplicates in source time keep the last).
    /// An empty list means speed 1.
    pub fn new(points: &[SpeedPoint], in_source: f64) -> Self {
        let mut pts: Vec<SpeedPoint> = points
            .iter()
            .filter(|p| p.source.is_finite() && p.speed.is_finite())
            .map(|p| SpeedPoint {
                source: p.source,
                speed: p.speed.max(MIN_SPEED),
            })
            .collect();
        pts.sort_by(|a, b| a.source.total_cmp(&b.source));
        pts.dedup_by(|later, earlier| {
            if later.source == earlier.source {
                *earlier = *later;
                true
            } else {
                false
            }
        });
        if pts.is_empty() {
            pts.push(SpeedPoint {
                source: in_source,
                speed: 1.0,
            });
        }

        // Lay the points out on a timeline that starts at the first point, then shift so that
        // `in_source` lands on offset 0.
        let mut segments = Vec::with_capacity(pts.len().saturating_sub(1));
        let mut t = 0.0;
        for w in pts.windows(2) {
            let (p, q) = (w[0], w[1]);
            let dt = 2.0 * (q.source - p.source) / (p.speed + q.speed);
            segments.push(Segment {
                t0: t,
                s0: p.source,
                v0: p.speed,
                a: (q.speed - p.speed) / dt,
                t1: t + dt,
                s1: q.source,
            });
            t += dt;
        }
        let mut map = TimeMap {
            segments,
            first: pts[0],
            last: *pts.last().unwrap(),
            t_first: 0.0,
            t_last: t,
        };
        let shift = map.timeline_at_unshifted(in_source);
        map.t_first -= shift;
        map.t_last -= shift;
        for seg in &mut map.segments {
            seg.t0 -= shift;
            seg.t1 -= shift;
        }
        map
    }

    fn timeline_at_unshifted(&self, s: f64) -> f64 {
        self.timeline_at(s)
    }

    /// Source time shown at timeline offset `t` (seconds).
    pub fn source_at(&self, t: f64) -> f64 {
        if t <= self.t_first {
            return self.first.source + (t - self.t_first) * self.first.speed;
        }
        if t >= self.t_last {
            return self.last.source + (t - self.t_last) * self.last.speed;
        }
        let i = self.segments.partition_point(|seg| seg.t1 <= t);
        self.segments[i.min(self.segments.len() - 1)].source_at(t)
    }

    /// Timeline offset at which source time `s` is shown (seconds). Inverse of [`source_at`](Self::source_at).
    pub fn timeline_at(&self, s: f64) -> f64 {
        if s <= self.first.source {
            return self.t_first + (s - self.first.source) / self.first.speed;
        }
        if s >= self.last.source {
            return self.t_last + (s - self.last.source) / self.last.speed;
        }
        let i = self.segments.partition_point(|seg| seg.s1 <= s);
        self.segments[i.min(self.segments.len() - 1)].timeline_at(s)
    }

    /// Instantaneous playback speed at timeline offset `t`.
    pub fn speed_at(&self, t: f64) -> f64 {
        if t <= self.t_first {
            return self.first.speed;
        }
        if t >= self.t_last {
            return self.last.speed;
        }
        let i = self.segments.partition_point(|seg| seg.t1 <= t);
        self.segments[i.min(self.segments.len() - 1)].speed_at(t)
    }

    pub fn is_constant(&self) -> bool {
        self.segments.iter().all(|s| s.a == 0.0) && self.first.speed == self.last.speed
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    fn close(a: f64, b: f64) -> bool {
        (a - b).abs() <= 1e-9 * (1.0 + a.abs().max(b.abs()))
    }

    #[test]
    fn constant_speed() {
        let m = TimeMap::constant(2.0, 10.0);
        assert!(close(m.source_at(0.0), 10.0));
        assert!(close(m.source_at(3.0), 16.0));
        assert!(close(m.timeline_at(16.0), 3.0));
        assert!(close(m.source_at(-1.0), 8.0));
        assert!(m.is_constant());
    }

    #[test]
    fn linear_ramp_matches_closed_form() {
        // 1× at source 0 to 3× at source 4: average speed 2, so the ramp takes 2 timeline seconds.
        let m = TimeMap::new(
            &[
                SpeedPoint {
                    source: 0.0,
                    speed: 1.0,
                },
                SpeedPoint {
                    source: 4.0,
                    speed: 3.0,
                },
            ],
            0.0,
        );
        assert!(close(m.timeline_at(4.0), 2.0));
        // a = 1/s²: s(t) = t + t²/2.
        assert!(close(m.source_at(1.0), 1.5));
        assert!(close(m.speed_at(1.0), 2.0));
        // After the last point: constant 3×.
        assert!(close(m.source_at(3.0), 7.0));
        assert!(!m.is_constant());
    }

    #[test]
    fn in_point_inside_ramp_is_offset_zero() {
        let pts = [
            SpeedPoint {
                source: 0.0,
                speed: 1.0,
            },
            SpeedPoint {
                source: 4.0,
                speed: 3.0,
            },
        ];
        let m = TimeMap::new(&pts, 1.5);
        assert!(close(m.source_at(0.0), 1.5));
        assert!(close(m.timeline_at(4.0), 1.0));
    }

    #[test]
    fn speeds_are_clamped() {
        let m = TimeMap::new(
            &[SpeedPoint {
                source: 0.0,
                speed: 0.0,
            }],
            0.0,
        );
        assert!(close(m.source_at(1000.0), 1.0));
    }

    fn points() -> impl Strategy<Value = Vec<SpeedPoint>> {
        prop::collection::vec((0.0f64..600.0, 0.01f64..16.0), 1..12).prop_map(|v| {
            v.into_iter()
                .map(|(source, speed)| SpeedPoint { source, speed })
                .collect()
        })
    }

    proptest! {
        #[test]
        fn round_trips_and_is_monotonic(pts in points(), in_source in 0.0f64..600.0, t in -100.0f64..2000.0) {
            let m = TimeMap::new(&pts, in_source);
            prop_assert!(close(m.source_at(0.0), in_source));
            let s = m.source_at(t);
            prop_assert!((m.timeline_at(s) - t).abs() < 1e-6, "t={t} s={s} back={}", m.timeline_at(s));
            prop_assert!(m.source_at(t + 0.01) > s);
            prop_assert!(m.speed_at(t) >= MIN_SPEED * 0.999);
        }
    }
}
