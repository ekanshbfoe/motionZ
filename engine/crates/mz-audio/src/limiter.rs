//! Look-ahead peak limiter for the master bus: keeps the mix below the ceiling without clipping,
//! deterministic so preview and export match.

pub struct Limiter {
    ceiling: f32,
    lookahead: usize,
    release_coeff: f32,
    gain: f32,
    /// Delay line of stereo frames.
    delay: Vec<[f32; 2]>,
    pos: usize,
    /// Running window of required gains (min over the look-ahead window).
    needs: std::collections::VecDeque<f32>,
}

impl Limiter {
    /// `ceiling` in linear amplitude (e.g. 0.891 = -1 dBFS).
    pub fn new(rate: u32, ceiling: f32) -> Self {
        let lookahead = (rate as f32 * 0.005) as usize; // 5 ms
        let release = 0.08; // seconds
        Limiter {
            ceiling,
            lookahead: lookahead.max(1),
            release_coeff: (-1.0 / (release * rate as f32)).exp(),
            gain: 1.0,
            delay: vec![[0.0; 2]; lookahead.max(1)],
            pos: 0,
            needs: std::collections::VecDeque::with_capacity(lookahead.max(1) + 1),
        }
    }

    pub fn reset(&mut self) {
        self.gain = 1.0;
        self.delay.iter_mut().for_each(|f| *f = [0.0; 2]);
        self.pos = 0;
        self.needs.clear();
    }

    /// Latency in frames (the look-ahead); callers shift their clock by this.
    pub fn latency(&self) -> usize {
        self.lookahead
    }

    /// Processes interleaved stereo in place.
    pub fn process(&mut self, buf: &mut [f32]) {
        for frame in buf.chunks_exact_mut(2) {
            let peak = frame[0].abs().max(frame[1].abs());
            let need = if peak > self.ceiling {
                self.ceiling / peak
            } else {
                1.0
            };
            self.needs.push_back(need);
            if self.needs.len() > self.lookahead {
                self.needs.pop_front();
            }
            let target = self.needs.iter().copied().fold(1.0f32, f32::min);
            // Attack instantly to what the window needs; release smoothly.
            self.gain = if target < self.gain {
                target
            } else {
                target + (self.gain - target) * self.release_coeff
            };
            let delayed = self.delay[self.pos];
            self.delay[self.pos] = [frame[0], frame[1]];
            self.pos = (self.pos + 1) % self.lookahead;
            frame[0] = (delayed[0] * self.gain).clamp(-self.ceiling, self.ceiling);
            frame[1] = (delayed[1] * self.gain).clamp(-self.ceiling, self.ceiling);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn quiet_audio_passes_unchanged_after_latency() {
        let mut l = Limiter::new(48_000, 0.9);
        let input: Vec<f32> = (0..2000).map(|i| ((i as f32) * 0.01).sin() * 0.3).collect();
        let mut buf = input.clone();
        l.process(&mut buf);
        let lat = l.latency() * 2;
        for i in lat..buf.len() {
            assert!((buf[i] - input[i - lat]).abs() < 1e-6);
        }
    }

    #[test]
    fn loud_audio_never_exceeds_the_ceiling() {
        let mut l = Limiter::new(48_000, 0.891);
        let mut buf: Vec<f32> = (0..48_000)
            .map(|i| ((i as f32) * 0.05).sin() * 3.0)
            .collect();
        l.process(&mut buf);
        assert!(buf.iter().all(|v| v.abs() <= 0.891 + 1e-6));
        // And is not crushed to silence.
        assert!(buf.iter().any(|v| v.abs() > 0.8));
    }
}
