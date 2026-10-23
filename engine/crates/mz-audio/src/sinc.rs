//! Windowed-sinc interpolation at arbitrary fractional positions.
//!
//! One kernel does both sample-rate conversion and speed changes: the output sample at source
//! position `p` (in source frames, fractional) is the sinc-weighted sum of nearby source frames.
//! When reading faster than real time (`step > 1`), the kernel is widened to low-pass below the
//! new Nyquist frequency, so speeding audio up does not alias.

use crate::source::{to_stereo, PcmSource};

/// Zero crossings of the kernel on each side at unity step.
const HALF_TAPS: usize = 24;
/// Table resolution: kernel samples per unit of distance.
const OVERSAMPLE: usize = 256;
/// Cutoff slightly below Nyquist to leave room for the transition band.
const CUTOFF: f64 = 0.94;
const KAISER_BETA: f64 = 8.6;

fn bessel_i0(x: f64) -> f64 {
    let mut sum = 1.0;
    let mut term = 1.0;
    let half = x / 2.0;
    for k in 1..50 {
        term *= (half / k as f64) * (half / k as f64);
        sum += term;
        if term < 1e-12 * sum {
            break;
        }
    }
    sum
}

pub struct SincResampler {
    /// Kernel values at distances 0, 1/OVERSAMPLE, …, HALF_TAPS (unit step, cutoff applied).
    table: Vec<f32>,
    scratch: Vec<f32>,
}

impl Default for SincResampler {
    fn default() -> Self {
        Self::new()
    }
}

impl SincResampler {
    pub fn new() -> Self {
        let n = HALF_TAPS * OVERSAMPLE + 2;
        let denom = bessel_i0(KAISER_BETA);
        let table = (0..n)
            .map(|i| {
                let x = i as f64 / OVERSAMPLE as f64;
                if x > HALF_TAPS as f64 {
                    return 0.0;
                }
                let sinc = if x == 0.0 {
                    CUTOFF
                } else {
                    (std::f64::consts::PI * x * CUTOFF).sin() / (std::f64::consts::PI * x)
                };
                let r = x / HALF_TAPS as f64;
                let window = bessel_i0(KAISER_BETA * (1.0 - r * r).max(0.0).sqrt()) / denom;
                (sinc * window) as f32
            })
            .collect();
        SincResampler {
            table,
            scratch: Vec::new(),
        }
    }

    fn kernel(&self, d: f64) -> f32 {
        let x = d.abs() * OVERSAMPLE as f64;
        let i = x as usize;
        if i + 1 >= self.table.len() {
            return 0.0;
        }
        let f = (x - i as f64) as f32;
        self.table[i] + (self.table[i + 1] - self.table[i]) * f
    }

    /// Writes `n` stereo frames into `out`: frame `k` is the source at position `p0 + k·step`
    /// (source frames). `step` is source frames per output frame (rate ratio × speed); negative
    /// steps play backwards. The kernel widens by `max(1, |step|)` to prevent aliasing.
    pub fn render(
        &mut self,
        src: &mut dyn PcmSource,
        p0: f64,
        step: f64,
        n: usize,
        out: &mut [f32],
    ) {
        let ch = src.channels().max(1);
        let widen = step.abs().max(1.0);
        let reach = (HALF_TAPS as f64 * widen).ceil() as i64 + 1;
        let lo = (p0.min(p0 + step * n as f64)).floor() as i64 - reach;
        let hi = (p0.max(p0 + step * n as f64)).ceil() as i64 + reach;
        let span = (hi - lo + 1).max(1) as usize;
        self.scratch.resize(span * ch, 0.0);
        let mut scratch = std::mem::take(&mut self.scratch);
        src.read(lo, &mut scratch[..span * ch]);
        let gain = (1.0 / widen) as f32;
        for k in 0..n {
            let p = p0 + step * k as f64;
            let centre = p.floor() as i64;
            let first = (centre - reach + 1).max(lo);
            let last = (centre + reach).min(hi);
            let (mut l, mut r) = (0.0f32, 0.0f32);
            for j in first..=last {
                let w = self.kernel((p - j as f64) / widen);
                if w == 0.0 {
                    continue;
                }
                let base = (j - lo) as usize * ch;
                let (sl, sr) = to_stereo(&scratch[base..base + ch]);
                l += sl * w;
                r += sr * w;
            }
            out[k * 2] = l * gain;
            out[k * 2 + 1] = r * gain;
        }
        self.scratch = scratch;
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::source::MemoryPcm;

    fn rms(x: &[f32]) -> f32 {
        (x.iter().map(|v| v * v).sum::<f32>() / x.len() as f32).sqrt()
    }

    /// Frequency estimate from zero crossings of the left channel.
    fn freq(stereo: &[f32], rate: f64) -> f64 {
        let left: Vec<f32> = stereo.iter().step_by(2).copied().collect();
        let crossings = left
            .windows(2)
            .filter(|w| w[0] <= 0.0 && w[1] > 0.0)
            .count();
        crossings as f64 * rate / left.len() as f64
    }

    #[test]
    fn integer_positions_reproduce_the_source() {
        let mut src = MemoryPcm::sine(48_000, 1, 440.0, 1.0, 0.5);
        let mut rs = SincResampler::new();
        let mut out = vec![0.0; 2000];
        rs.render(&mut src, 1000.0, 1.0, 1000, &mut out);
        for k in 0..1000 {
            let expect = src.samples[1000 + k];
            assert!(
                (out[k * 2] - expect).abs() < 2e-3,
                "k={k}: {} vs {expect}",
                out[k * 2]
            );
        }
    }

    #[test]
    fn converts_44k1_to_48k_preserving_pitch() {
        let mut src = MemoryPcm::sine(44_100, 2, 1000.0, 1.0, 0.5);
        let mut rs = SincResampler::new();
        let n = 24_000;
        let mut out = vec![0.0; n * 2];
        rs.render(&mut src, 2000.0, 44_100.0 / 48_000.0, n, &mut out);
        let f = freq(&out, 48_000.0);
        assert!((f - 1000.0).abs() < 3.0, "{f}");
        assert!((rms(&out) - 0.5 / 2f32.sqrt()).abs() < 0.01);
    }

    #[test]
    fn double_speed_doubles_pitch_without_aliasing() {
        // 15 kHz played at 2× would alias to 30 kHz → folded; the widened kernel removes it.
        let mut hi = MemoryPcm::sine(48_000, 1, 15_000.0, 1.0, 0.5);
        let mut rs = SincResampler::new();
        let mut out = vec![0.0; 9600];
        rs.render(&mut hi, 4000.0, 2.0, 4800, &mut out);
        assert!(rms(&out) < 0.02, "aliased energy {}", rms(&out));
        let mut lo = MemoryPcm::sine(48_000, 1, 500.0, 2.0, 0.5);
        rs.render(&mut lo, 4000.0, 2.0, 4800, &mut out);
        let f = freq(&out, 48_000.0);
        assert!((f - 1000.0).abs() < 5.0, "{f}");
    }

    #[test]
    fn reverse_reads_backwards() {
        let mut src = MemoryPcm {
            rate: 48_000,
            channels: 1,
            samples: (0..200).map(|i| i as f32 / 200.0).collect(),
        };
        let mut rs = SincResampler::new();
        let mut out = vec![0.0; 20];
        rs.render(&mut src, 150.0, -1.0, 10, &mut out);
        assert!(out[0] > out[18], "{out:?}");
        assert!((out[0] - 0.75).abs() < 0.01);
    }
}
