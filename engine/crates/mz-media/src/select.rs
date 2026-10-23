//! Which decoded frame to show for a requested time (spec 19 §3).
//!
//! The frame shown at media time `t` is the last frame whose timestamp is at or before `t`
//! (plus a small tolerance for container rounding). A decoder delivers frames in presentation
//! order; [`FrameSelector`] holds the newest candidate until a later frame proves it is the one.

/// Tolerance for timestamp rounding in containers (µs).
pub const PTS_SLACK_US: i64 = 500;

#[derive(Debug, PartialEq, Eq)]
pub enum Decision<T> {
    /// Keep decoding; `drop` (if any) is a frame that will never be shown.
    Continue { drop: Option<T> },
    /// Show `show`; `next` is a later frame already decoded (keep it for the next request).
    Show { show: T, next: Option<(i64, T)> },
}

#[derive(Debug)]
pub struct FrameSelector<T> {
    target_us: i64,
    pending: Option<(i64, T)>,
}

impl<T> FrameSelector<T> {
    pub fn new(target_us: i64) -> Self {
        FrameSelector {
            target_us,
            pending: None,
        }
    }

    /// Starts from a frame decoded earlier (sequential playback without re-seeking).
    pub fn with_pending(target_us: i64, pending: Option<(i64, T)>) -> Self {
        let mut s = FrameSelector {
            target_us,
            pending: None,
        };
        if let Some((pts, f)) = pending {
            s.pending = Some((pts, f));
        }
        s
    }

    pub fn pending_pts(&self) -> Option<i64> {
        self.pending.as_ref().map(|p| p.0)
    }

    /// Feeds one decoded frame (in presentation order).
    pub fn offer(&mut self, pts_us: i64, frame: T) -> Decision<T> {
        if pts_us <= self.target_us + PTS_SLACK_US {
            let drop = self.pending.replace((pts_us, frame)).map(|p| p.1);
            return Decision::Continue { drop };
        }
        match self.pending.take() {
            // A later frame arrived: the pending one is the answer.
            Some((_, p)) => Decision::Show {
                show: p,
                next: Some((pts_us, frame)),
            },
            // The very first frame is already later than the target (e.g. t before the first frame).
            None => Decision::Show {
                show: frame,
                next: None,
            },
        }
    }

    /// End of stream: show whatever is pending (the last frame).
    pub fn finish(self) -> Option<T> {
        self.pending.map(|p| p.1)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn run(target: i64, pts: &[i64]) -> Option<i64> {
        let mut s = FrameSelector::new(target);
        for &p in pts {
            if let Decision::Show { show, .. } = s.offer(p, p) {
                return Some(show);
            }
        }
        s.finish()
    }

    #[test]
    fn picks_last_frame_at_or_before_target() {
        let pts = [0, 33_333, 66_667, 100_000];
        assert_eq!(run(0, &pts), Some(0));
        assert_eq!(
            run(33_000, &pts),
            Some(33_333),
            "within slack counts as reached"
        );
        assert_eq!(run(50_000, &pts), Some(33_333));
        assert_eq!(run(66_667, &pts), Some(66_667));
        assert_eq!(
            run(999_999, &pts),
            Some(100_000),
            "past the end shows the last frame"
        );
        assert_eq!(
            run(-10, &[5_000, 38_000]),
            Some(5_000),
            "before the first frame shows the first"
        );
    }

    #[test]
    fn hands_back_dropped_and_next_frames() {
        let mut s = FrameSelector::new(40_000);
        assert_eq!(s.offer(0, "a"), Decision::Continue { drop: None });
        assert_eq!(s.offer(33_000, "b"), Decision::Continue { drop: Some("a") });
        assert_eq!(
            s.offer(66_000, "c"),
            Decision::Show {
                show: "b",
                next: Some((66_000, "c"))
            }
        );
    }

    #[test]
    fn sequential_requests_reuse_the_next_frame() {
        let mut s = FrameSelector::with_pending(70_000, Some((66_000, "c")));
        assert_eq!(s.pending_pts(), Some(66_000));
        assert_eq!(
            s.offer(100_000, "d"),
            Decision::Show {
                show: "c",
                next: Some((100_000, "d"))
            }
        );
    }
}
