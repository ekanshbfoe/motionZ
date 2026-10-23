//! Checks on exported files, shared by device tests and the export screen's self-check.

/// Compares sample timestamps (µs) against the planned frame times.
#[derive(Clone, Debug, PartialEq)]
pub struct PtsCheck {
    pub frames: usize,
    pub expected_frames: usize,
    /// Largest |actual - planned| in µs.
    pub max_error_us: i64,
    pub monotonic: bool,
}

impl PtsCheck {
    pub fn ok(&self) -> bool {
        self.frames == self.expected_frames && self.monotonic && self.max_error_us <= 1
    }
}

/// `actual` in decode order is sorted first (B-frames reorder samples in the file).
pub fn check_pts(mut actual: Vec<i64>, planned_ns: &[i64]) -> PtsCheck {
    let monotonic_in_presentation = {
        actual.sort_unstable();
        actual.windows(2).all(|w| w[1] > w[0])
    };
    let max_error_us = actual
        .iter()
        .zip(planned_ns)
        .map(|(a, p)| (a - (p + 500) / 1000).abs())
        .max()
        .unwrap_or(i64::MAX);
    PtsCheck {
        frames: actual.len(),
        expected_frames: planned_ns.len(),
        max_error_us,
        monotonic: monotonic_in_presentation,
    }
}

/// Peak signal-to-noise ratio between two equal-size RGBA8 images, over RGB (dB; ∞ when identical).
pub fn psnr_rgb(a: &[u8], b: &[u8]) -> f64 {
    assert_eq!(a.len(), b.len());
    let mut se = 0f64;
    let mut n = 0f64;
    for (pa, pb) in a.chunks_exact(4).zip(b.chunks_exact(4)) {
        for c in 0..3 {
            let d = pa[c] as f64 - pb[c] as f64;
            se += d * d;
            n += 1.0;
        }
    }
    if se == 0.0 {
        f64::INFINITY
    } else {
        10.0 * (255.0 * 255.0 / (se / n)).log10()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pts_check() {
        let planned = [0, 33_333_333, 66_666_667];
        let ok = check_pts(vec![0, 66_667, 33_333], &planned);
        assert!(ok.ok(), "{ok:?}");
        let short = check_pts(vec![0, 33_333], &planned);
        assert!(!short.ok());
        let off = check_pts(vec![0, 33_400, 66_667], &planned);
        assert_eq!(off.max_error_us, 67);
    }

    #[test]
    fn psnr_values() {
        let a = vec![10u8, 20, 30, 255, 40, 50, 60, 255];
        assert!(psnr_rgb(&a, &a).is_infinite());
        let mut b = a.clone();
        b[0] = 11;
        let p = psnr_rgb(&a, &b);
        assert!(p > 50.0 && p < 60.0, "{p}");
    }
}
