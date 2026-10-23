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

/// Times (ms) of frames whose mean luma jumps above `threshold` (0..255) after a darker frame.
pub fn flash_times_ms(lumas: &[f32], frame_ms: f64, threshold: f32) -> Vec<f64> {
    let mut out = Vec::new();
    for (i, &l) in lumas.iter().enumerate() {
        let prev = if i == 0 { 0.0 } else { lumas[i - 1] };
        if l >= threshold && prev < threshold {
            out.push(i as f64 * frame_ms);
        }
    }
    out
}

/// Onset times (ms) of tone bursts in mono samples: where the 1 ms RMS rises above `threshold`
/// after at least `gap_ms` of quiet.
pub fn onset_times_ms(mono: &[f32], rate: u32, threshold: f32, gap_ms: f64) -> Vec<f64> {
    let win = (rate as usize / 1000).max(1);
    let mut out = Vec::new();
    let mut quiet_since = Some(0usize);
    let mut i = 0;
    while i + win <= mono.len() {
        let rms = (mono[i..i + win].iter().map(|v| v * v).sum::<f32>() / win as f32).sqrt();
        if rms >= threshold {
            if let Some(q) = quiet_since {
                if (i - q) as f64 * 1000.0 / rate as f64 >= gap_ms || out.is_empty() {
                    // Refine to the first sample above the threshold inside this window.
                    let first = (i..i + win)
                        .find(|&k| mono[k].abs() >= threshold)
                        .unwrap_or(i);
                    out.push(first as f64 * 1000.0 / rate as f64);
                }
            }
            quiet_since = None;
        } else if quiet_since.is_none() {
            quiet_since = Some(i);
        }
        i += win;
    }
    out
}

/// Pairs each flash with the nearest onset; returns |offsets| in ms (onset − flash).
pub fn av_offsets_ms(flashes: &[f64], onsets: &[f64]) -> Vec<f64> {
    flashes
        .iter()
        .filter_map(|f| {
            onsets
                .iter()
                .map(|o| o - f)
                .min_by(|a, b| a.abs().total_cmp(&b.abs()))
        })
        .collect()
}

#[cfg(test)]
mod av_tests {
    use super::*;

    #[test]
    fn detects_flashes_and_onsets() {
        let mut l = vec![10.0f32; 90];
        l[30] = 250.0;
        l[60] = 250.0;
        l[61] = 250.0;
        let f = flash_times_ms(&l, 1000.0 / 30.0, 128.0);
        assert_eq!(f.len(), 2);
        assert!(
            (f[0] - 1000.0).abs() < 1e-9 && (f[1] - 2000.0).abs() < 1e-9,
            "{f:?}"
        );
        let rate = 48_000;
        let mut a = vec![0.0f32; rate as usize * 3];
        for s in [1, 2] {
            for k in 0..480 {
                a[s * rate as usize + 24 + k] = ((k as f32) * 0.13).sin() * 0.5 + 0.4;
            }
        }
        let o = onset_times_ms(&a, rate, 0.1, 200.0);
        assert_eq!(o.len(), 2);
        assert!((o[0] - 1000.5).abs() < 0.1, "{o:?}");
        let off = av_offsets_ms(&[1000.0, 2000.0], &o);
        assert!(off.iter().all(|d| d.abs() < 1.0));
    }
}
