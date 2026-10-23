/// Random-access decoded audio, interleaved f32 in -1..1.
pub trait PcmSource: Send {
    fn sample_rate(&self) -> u32;
    fn channels(&self) -> usize;
    /// Total frames, when known.
    fn frames(&self) -> Option<i64>;
    /// Copies frames starting at `first` into `out` (interleaved, `out.len()` divisible by channels).
    /// Frames outside the media are silence. Returns the number of frames that were real audio.
    fn read(&mut self, first: i64, out: &mut [f32]) -> usize;
}

/// Fully decoded audio in memory (short clips, sound effects, tests).
#[derive(Clone, Debug)]
pub struct MemoryPcm {
    pub rate: u32,
    pub channels: usize,
    pub samples: Vec<f32>,
}

impl MemoryPcm {
    /// A sine tone, for tests and the A/V sync fixture.
    pub fn sine(rate: u32, channels: usize, hz: f64, seconds: f64, amp: f32) -> Self {
        let n = (rate as f64 * seconds) as usize;
        let mut samples = Vec::with_capacity(n * channels);
        for i in 0..n {
            let v = (std::f64::consts::TAU * hz * i as f64 / rate as f64).sin() as f32 * amp;
            for _ in 0..channels {
                samples.push(v);
            }
        }
        MemoryPcm {
            rate,
            channels,
            samples,
        }
    }
}

impl PcmSource for MemoryPcm {
    fn sample_rate(&self) -> u32 {
        self.rate
    }

    fn channels(&self) -> usize {
        self.channels
    }

    fn frames(&self) -> Option<i64> {
        Some((self.samples.len() / self.channels) as i64)
    }

    fn read(&mut self, first: i64, out: &mut [f32]) -> usize {
        let ch = self.channels;
        let total = (self.samples.len() / ch) as i64;
        let n = out.len() / ch;
        let mut real = 0;
        for i in 0..n {
            let f = first + i as i64;
            let dst = &mut out[i * ch..(i + 1) * ch];
            if (0..total).contains(&f) {
                dst.copy_from_slice(&self.samples[f as usize * ch..f as usize * ch + ch]);
                real += 1;
            } else {
                dst.fill(0.0);
            }
        }
        real
    }
}

/// Converts any channel layout to stereo: mono is duplicated, more than two channels keep the
/// front pair mixed with the rest at -3 dB.
pub fn to_stereo(frame: &[f32]) -> (f32, f32) {
    match frame.len() {
        0 => (0.0, 0.0),
        1 => (frame[0], frame[0]),
        2 => (frame[0], frame[1]),
        n => {
            let rest =
                frame[2..].iter().sum::<f32>() * std::f32::consts::FRAC_1_SQRT_2 / (n - 2) as f32;
            (frame[0] + rest, frame[1] + rest)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn memory_pcm_reads_with_silence_outside() {
        let mut m = MemoryPcm {
            rate: 10,
            channels: 1,
            samples: vec![0.1, 0.2, 0.3],
        };
        let mut out = [9.0f32; 5];
        assert_eq!(m.read(-1, &mut out), 3);
        assert_eq!(out, [0.0, 0.1, 0.2, 0.3, 0.0]);
    }

    #[test]
    fn channel_conversion() {
        assert_eq!(to_stereo(&[0.5]), (0.5, 0.5));
        assert_eq!(to_stereo(&[0.1, 0.2]), (0.1, 0.2));
        let (l, r) = to_stereo(&[0.0, 0.0, 1.0, 1.0]);
        assert!((l - std::f32::consts::FRAC_1_SQRT_2).abs() < 1e-6 && l == r);
    }
}

/// Serves decoded-audio cache files by media id.
#[derive(Default)]
pub struct PcmFileProvider {
    pub files: std::collections::HashMap<mz_model::Id, crate::pcmfile::PcmFile>,
}

impl crate::mixer::AudioProvider for PcmFileProvider {
    fn source(&mut self, media: mz_model::Id) -> Option<&mut dyn PcmSource> {
        self.files.get_mut(&media).map(|f| f as &mut dyn PcmSource)
    }
}
