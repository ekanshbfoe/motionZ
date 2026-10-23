//! Closed-loop control of the preview scale (PLAN.md §2.4): drop quickly when frames run long,
//! climb slowly when there is headroom, and never oscillate.

use serde::{Deserialize, Serialize};

/// Preview scales the governor moves between (fractions of the view's pixel size).
pub const STEPS: [f32; 5] = [1.0, 0.85, 0.75, 0.5, 0.33];

#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct GovernorConfig {
    /// Target frame time in ms (from the fps cap).
    pub budget_ms: f32,
    /// EWMA smoothing factor per frame.
    pub alpha: f32,
    /// Step down when the smoothed frame time exceeds budget × this.
    pub down_ratio: f32,
    /// Step up when it stays under budget × this ...
    pub up_ratio: f32,
    /// ... for this many consecutive frames.
    pub up_frames: u32,
    /// Frames to wait after any change before judging again (let caches settle).
    pub settle_frames: u32,
    pub min_scale: f32,
    pub max_scale: f32,
}

impl GovernorConfig {
    pub fn for_fps(fps: f32, min_scale: f32, max_scale: f32) -> Self {
        GovernorConfig {
            budget_ms: 1000.0 / fps.max(1.0),
            alpha: 0.2,
            down_ratio: 1.15,
            up_ratio: 0.6,
            up_frames: (fps * 3.0) as u32,
            settle_frames: (fps * 0.5) as u32,
            min_scale,
            max_scale,
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum GovernorEvent {
    Down { from: f32, to: f32, avg_ms: f32 },
    Up { from: f32, to: f32, avg_ms: f32 },
}

#[derive(Clone, Debug)]
pub struct Governor {
    cfg: GovernorConfig,
    idx: usize,
    ewma: Option<f32>,
    under: u32,
    settle: u32,
}

impl Governor {
    pub fn new(cfg: GovernorConfig, start_scale: f32) -> Self {
        let mut g = Governor {
            cfg,
            idx: 0,
            ewma: None,
            under: 0,
            settle: cfg.settle_frames,
        };
        g.idx = g.nearest(start_scale.clamp(cfg.min_scale, cfg.max_scale));
        g
    }

    fn nearest(&self, s: f32) -> usize {
        (0..STEPS.len())
            .min_by(|&a, &b| (STEPS[a] - s).abs().total_cmp(&(STEPS[b] - s).abs()))
            .unwrap_or(0)
    }

    pub fn scale(&self) -> f32 {
        STEPS[self.idx]
    }

    pub fn average_ms(&self) -> Option<f32> {
        self.ewma
    }

    /// Changes the limits (policy update: heat, memory). Applies immediately if the current scale is out of range.
    pub fn reconfigure(&mut self, cfg: GovernorConfig) -> Option<GovernorEvent> {
        let from = self.scale();
        self.cfg = cfg;
        if from > cfg.max_scale || from < cfg.min_scale {
            self.idx = self.nearest(from.clamp(cfg.min_scale, cfg.max_scale));
            self.settle = cfg.settle_frames;
            self.under = 0;
            let to = self.scale();
            let avg_ms = self.ewma.unwrap_or(0.0);
            return Some(if to < from {
                GovernorEvent::Down { from, to, avg_ms }
            } else {
                GovernorEvent::Up { from, to, avg_ms }
            });
        }
        None
    }

    /// Feeds one frame's render time; returns a scale change if one happened.
    pub fn frame(&mut self, ms: f32) -> Option<GovernorEvent> {
        let a = self.cfg.alpha;
        let avg = match self.ewma {
            None => ms,
            Some(e) => e + a * (ms - e),
        };
        self.ewma = Some(avg);
        if self.settle > 0 {
            self.settle -= 1;
            return None;
        }
        let from = self.scale();
        if avg > self.cfg.budget_ms * self.cfg.down_ratio
            && self.idx + 1 < STEPS.len()
            && STEPS[self.idx + 1] >= self.cfg.min_scale - 1e-6
        {
            self.idx += 1;
            self.after_change(avg * (STEPS[self.idx] / from).powi(2));
            return Some(GovernorEvent::Down {
                from,
                to: self.scale(),
                avg_ms: avg,
            });
        }
        if avg < self.cfg.budget_ms * self.cfg.up_ratio {
            self.under += 1;
            if self.under >= self.cfg.up_frames
                && self.idx > 0
                && STEPS[self.idx - 1] <= self.cfg.max_scale + 1e-6
            {
                self.idx -= 1;
                self.after_change(avg * (STEPS[self.idx] / from).powi(2));
                return Some(GovernorEvent::Up {
                    from,
                    to: self.scale(),
                    avg_ms: avg,
                });
            }
        } else {
            self.under = 0;
        }
        None
    }

    fn after_change(&mut self, predicted_ms: f32) {
        // Cost scales roughly with pixel count; restart the average from the prediction.
        self.ewma = Some(predicted_ms);
        self.under = 0;
        self.settle = self.cfg.settle_frames;
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    fn gov() -> Governor {
        Governor::new(GovernorConfig::for_fps(30.0, 0.33, 1.0), 1.0)
    }

    #[test]
    fn steps_down_under_load_then_recovers() {
        let mut g = gov();
        // Frames cost 60 ms at full scale (budget 33 ms): cost ∝ scale².
        let mut downs = 0;
        for _ in 0..300 {
            let cost = 60.0 * g.scale().powi(2);
            if let Some(GovernorEvent::Down { .. }) = g.frame(cost) {
                downs += 1;
            }
        }
        assert!(
            g.scale() <= 0.75 && g.scale() >= 0.5,
            "settled at {}",
            g.scale()
        );
        assert!(downs >= 1);
        // Load disappears: climbs back, one step at a time, after sustained headroom.
        for _ in 0..1000 {
            g.frame(5.0);
        }
        assert_eq!(g.scale(), 1.0);
    }

    #[test]
    fn does_not_oscillate_near_budget() {
        let mut g = gov();
        let mut changes = 0;
        for i in 0..2000 {
            let cost = 30.0 * g.scale().powi(2) + if i % 7 == 0 { 8.0 } else { 0.0 };
            if g.frame(cost).is_some() {
                changes += 1;
            }
        }
        assert!(changes <= 2, "{changes} changes");
    }

    #[test]
    fn reconfigure_clamps_immediately() {
        let mut g = gov();
        let ev = g.reconfigure(GovernorConfig::for_fps(24.0, 0.33, 0.5));
        assert!(matches!(ev, Some(GovernorEvent::Down { to, .. }) if to == 0.5));
        assert_eq!(g.scale(), 0.5);
    }

    proptest! {
        #[test]
        fn scale_stays_within_limits(costs in prop::collection::vec(0.0f32..200.0, 1..500), min_i in 0usize..5) {
            let min = STEPS[min_i];
            let mut g = Governor::new(GovernorConfig::for_fps(60.0, min, 1.0), 1.0);
            for c in costs {
                g.frame(c);
                prop_assert!(g.scale() >= min - 1e-6 && g.scale() <= 1.0);
            }
        }
    }
}
