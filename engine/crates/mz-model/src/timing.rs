//! How a clip maps timeline time to media or nested-scene time (spec 06 §6, §8, §9).

use serde::{Deserialize, Serialize};

use mz_time::{Lifespan, MediaRange, Ms, SpeedPoint, TimeMap};

use crate::easing::Easing;
use crate::track::{EvalCtx, Track};

/// A speed keyframe: playback rate `speed` at media time `at` (ms). The easing shapes the
/// segment arriving at this key; linear means the speed changes evenly over timeline time.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SpeedKey {
    pub at: Ms,
    pub speed: f32,
    #[serde(default, skip_serializing_if = "is_linear")]
    pub easing: Easing,
}

fn is_linear(e: &Easing) -> bool {
    *e == Easing::Linear
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(untagged)]
pub enum Speed {
    Constant(f32),
    Ramp(Vec<SpeedKey>),
}

impl Default for Speed {
    fn default() -> Self {
        Speed::Constant(1.0)
    }
}

/// Eased speed segments are sampled at most this far apart in media time.
const RAMP_SAMPLE_MS: f64 = 50.0;
const RAMP_MAX_SAMPLES: usize = 250;

/// Trim, loop, speed and direction of a clip's media.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct ClipTiming {
    /// Media time shown at the clip's start.
    pub in_point: Ms,
    /// Media time where the clip's media ends (exclusive); `None` = end of the media.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub out_point: Option<Ms>,
    pub looped: bool,
    pub speed: Speed,
    pub reversed: bool,
    /// A freeze frame: shows this media time for the whole clip (audio is silent).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub hold: Option<Ms>,
    /// Time remap: media time in ms, keyed over the clip's lifespan like any other track.
    /// Overrides speed, loop and reversal (reverse by keying a falling curve).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub remap: Option<Track<f32>>,
}

impl ClipTiming {
    /// Builds the timeline↔media map, sampling eased speed segments (spec 06 §8.3).
    pub fn time_map(&self) -> TimeMap {
        let in_s = self.in_point as f64 / 1000.0;
        match &self.speed {
            Speed::Constant(v) => TimeMap::constant(*v as f64, in_s),
            Speed::Ramp(keys) => {
                let mut sorted: Vec<&SpeedKey> = keys.iter().collect();
                sorted.sort_by_key(|k| k.at);
                let mut points = Vec::with_capacity(sorted.len());
                for (i, k) in sorted.iter().enumerate() {
                    if i > 0 && k.easing != Easing::Linear {
                        let prev = sorted[i - 1];
                        let span = (k.at - prev.at) as f64;
                        let n =
                            ((span / RAMP_SAMPLE_MS).ceil() as usize).clamp(1, RAMP_MAX_SAMPLES);
                        for j in 1..n {
                            let f = j as f64 / n as f64;
                            let u = k.easing.apply(f as f32) as f64;
                            points.push(SpeedPoint {
                                source: (prev.at as f64 + span * f) / 1000.0,
                                speed: prev.speed as f64 + (k.speed - prev.speed) as f64 * u,
                            });
                        }
                    }
                    points.push(SpeedPoint {
                        source: k.at as f64 / 1000.0,
                        speed: k.speed as f64,
                    });
                }
                TimeMap::new(&points, in_s)
            }
        }
    }

    /// Media time (ms, fractional) at timeline time `t` for a clip spanning `span`, given the
    /// media's duration. Applies speed, loop or hold at the out point, and reversal.
    pub fn media_time(&self, span: Lifespan, media_duration: Option<Ms>, t: f64) -> f64 {
        let out = self.out_point.or(media_duration).unwrap_or(i64::MAX / 4);
        let len = (out - self.in_point).max(1) as f64;
        let offset_s = (t.min(span.end as f64) - span.start as f64).max(0.0) / 1000.0;
        // Media that reports no length (or an out point at 0) still has a first frame.
        let last = (out - 1).max(0);
        if let Some(h) = self.hold {
            return h.clamp(0, last) as f64;
        }
        if let Some(r) = &self.remap {
            let p = offset_s * 1000.0 / (span.end - span.start).max(1) as f64;
            let m = r.sample(EvalCtx::new(p, offset_s)) as f64;
            return m.clamp(0.0, last as f64);
        }
        let raw = match &self.speed {
            Speed::Constant(v) if !self.looped => {
                return self.finish(
                    self.in_point as f64 + (offset_s * 1000.0 * *v as f64).min(len - 1.0),
                    len,
                );
            }
            _ => self.time_map().source_at(offset_s) * 1000.0,
        };
        let d = raw - self.in_point as f64;
        let d = if self.looped {
            d.rem_euclid(len)
        } else {
            d.clamp(0.0, len - 1.0)
        };
        self.finish(self.in_point as f64 + d, len)
    }

    /// Whether a non-looping clip has run out of media at timeline time `t` (audio goes silent
    /// there; video holds its last frame).
    pub fn is_exhausted(&self, span: Lifespan, media_duration: Option<Ms>, t: f64) -> bool {
        if self.hold.is_some() {
            return true;
        }
        if self.looped || self.remap.is_some() {
            return false;
        }
        let out = self.out_point.or(media_duration).unwrap_or(i64::MAX / 4);
        let len = (out - self.in_point).max(1) as f64;
        let offset_s = (t.min(span.end as f64) - span.start as f64).max(0.0) / 1000.0;
        let raw = match &self.speed {
            Speed::Constant(v) => self.in_point as f64 + offset_s * 1000.0 * *v as f64,
            _ => self.time_map().source_at(offset_s) * 1000.0,
        };
        raw - self.in_point as f64 >= len
    }

    fn finish(&self, m: f64, len: f64) -> f64 {
        if self.reversed {
            // Mirror within [in, in + len).
            2.0 * self.in_point as f64 + len - 1.0 - m
        } else {
            m
        }
    }

    /// Constant-speed shortcut used by the UI and by audio scheduling.
    pub fn media_range(&self, media_duration: Ms) -> MediaRange {
        MediaRange {
            in_point: self.in_point,
            out_point: self.out_point.unwrap_or(media_duration),
            looped: self.looped,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn constant_speed_trim_and_hold() {
        let c = ClipTiming {
            in_point: 1000,
            speed: Speed::Constant(2.0),
            ..Default::default()
        };
        let span = Lifespan::new(500, 5500);
        assert_eq!(c.media_time(span, Some(4000), 500.0), 1000.0);
        assert_eq!(c.media_time(span, Some(4000), 1000.0), 2000.0);
        // Holds the last media millisecond (3999) once the 3 s of remaining media run out.
        assert_eq!(c.media_time(span, Some(4000), 4000.0), 3999.0);
    }

    #[test]
    fn exhaustion_is_detected_only_without_looping() {
        let c = ClipTiming {
            out_point: Some(1000),
            speed: Speed::Constant(2.0),
            ..Default::default()
        };
        let span = Lifespan::new(0, 4000);
        assert!(!c.is_exhausted(span, None, 499.0));
        assert!(c.is_exhausted(span, None, 500.0));
        let l = ClipTiming { looped: true, ..c };
        assert!(!l.is_exhausted(span, None, 3000.0));
    }

    #[test]
    fn freeze_frame_and_time_remap() {
        use crate::track::Keyframe;
        let span = Lifespan::new(1000, 5000);
        let f = ClipTiming {
            hold: Some(1200),
            ..Default::default()
        };
        assert_eq!(f.media_time(span, Some(3000), 1000.0), 1200.0);
        assert_eq!(f.media_time(span, Some(3000), 4000.0), 1200.0);
        assert!(f.is_exhausted(span, Some(3000), 2000.0));
        // Remap (4 s clip): forward to 2 s over the first second, then back to 0 over two.
        let r = ClipTiming {
            remap: Some(Track::keyed(vec![
                Keyframe::new(0.0, 0.0),
                Keyframe::new(0.25, 2000.0),
                Keyframe::new(0.75, 0.0),
            ])),
            speed: Speed::Constant(4.0),
            ..Default::default()
        };
        assert_eq!(r.media_time(span, Some(3000), 1500.0), 1000.0);
        assert_eq!(r.media_time(span, Some(3000), 2000.0), 2000.0);
        assert_eq!(r.media_time(span, Some(3000), 3000.0), 1000.0);
        assert!(!r.is_exhausted(span, Some(3000), 4900.0));
    }

    #[test]
    fn media_without_length_holds_its_first_frame() {
        use crate::track::Keyframe;
        let span = Lifespan::new(0, 2000);
        let hold = ClipTiming {
            hold: Some(500),
            ..Default::default()
        };
        assert_eq!(hold.media_time(span, Some(0), 1000.0), 0.0);
        let remap = ClipTiming {
            remap: Some(Track::keyed(vec![
                Keyframe::new(0.0, 0.0),
                Keyframe::new(1.0, 900.0),
            ])),
            out_point: Some(0),
            ..Default::default()
        };
        assert_eq!(remap.media_time(span, None, 1500.0), 0.0);
        let plain = ClipTiming::default();
        assert_eq!(plain.media_time(span, Some(0), 1500.0), 0.0);
    }

    #[test]
    fn looping_and_reversal() {
        let c = ClipTiming {
            in_point: 0,
            out_point: Some(1000),
            looped: true,
            ..Default::default()
        };
        let span = Lifespan::new(0, 10_000);
        assert!((c.media_time(span, None, 2500.0) - 500.0).abs() < 1e-6);
        let r = ClipTiming {
            reversed: true,
            out_point: Some(1000),
            ..Default::default()
        };
        assert!((r.media_time(span, None, 0.0) - 999.0).abs() < 1e-6);
        assert!((r.media_time(span, None, 999.0) - 0.0).abs() < 1e-6);
    }

    #[test]
    fn speed_ramp_matches_time_map() {
        let c = ClipTiming {
            speed: Speed::Ramp(vec![
                SpeedKey {
                    at: 0,
                    speed: 1.0,
                    easing: Easing::Linear,
                },
                SpeedKey {
                    at: 4000,
                    speed: 3.0,
                    easing: Easing::Linear,
                },
            ]),
            ..Default::default()
        };
        // s(t) = t + t²/2 (seconds): at t = 1 s, media = 1.5 s.
        let m = c.media_time(Lifespan::new(0, 10_000), Some(60_000), 1000.0);
        assert!((m - 1500.0).abs() < 1e-6, "{m}");
    }

    #[test]
    fn eased_ramp_is_sampled() {
        let c = ClipTiming {
            speed: Speed::Ramp(vec![
                SpeedKey {
                    at: 0,
                    speed: 1.0,
                    easing: Easing::Linear,
                },
                SpeedKey {
                    at: 1000,
                    speed: 2.0,
                    easing: Easing::EASE_IN_OUT,
                },
            ]),
            ..Default::default()
        };
        let map = c.time_map();
        // Monotonic and passes through both ends.
        let mut last = -1.0;
        for i in 0..100 {
            let s = map.source_at(i as f64 * 0.02);
            assert!(s > last);
            last = s;
        }
    }
}
