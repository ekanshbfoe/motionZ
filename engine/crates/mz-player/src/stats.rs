use std::collections::VecDeque;

/// Rolling frame timings (last 240 frames).
#[derive(Clone, Debug, Default)]
pub struct FrameTimes {
    samples: VecDeque<f32>,
}

impl FrameTimes {
    const CAP: usize = 240;

    pub fn push(&mut self, ms: f32) {
        if self.samples.len() == Self::CAP {
            self.samples.pop_front();
        }
        self.samples.push_back(ms);
    }

    pub fn len(&self) -> usize {
        self.samples.len()
    }

    pub fn is_empty(&self) -> bool {
        self.samples.is_empty()
    }

    pub fn mean(&self) -> f32 {
        if self.samples.is_empty() {
            0.0
        } else {
            self.samples.iter().sum::<f32>() / self.samples.len() as f32
        }
    }

    pub fn percentile(&self, p: f32) -> f32 {
        if self.samples.is_empty() {
            return 0.0;
        }
        let mut v: Vec<f32> = self.samples.iter().copied().collect();
        v.sort_by(f32::total_cmp);
        let i = ((p / 100.0) * (v.len() - 1) as f32).round() as usize;
        v[i.min(v.len() - 1)]
    }
}

/// A snapshot of the player's state for the UI and test reports.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct PlayerStats {
    pub frames_rendered: u64,
    pub playing: bool,
    /// Current timeline time, ms.
    pub time_ms: f64,
    /// GPU+CPU time to produce a frame (render call through swap), ms.
    pub render_ms_mean: f32,
    pub render_ms_p95: f32,
    /// Interval between presented frames, ms.
    pub interval_ms_mean: f32,
    pub interval_ms_p95: f32,
    pub output: (u32, u32),
    /// Current preview render scale chosen by the governor (1.0 = full resolution).
    pub preview_scale: f32,
    /// How often the governor changed the scale.
    pub scale_changes: u32,
    /// Playback is clocked by the audio device.
    pub audio_active: bool,
    pub audio_underruns: u32,
    /// |frame time − heard audio time| at present, ms (mean and 95th percentile).
    pub av_offset_ms_mean: f32,
    pub av_offset_ms_p95: f32,
    pub gpu_renderer: String,
    pub gpu_max_texture_size: u32,
    pub gpu_half_float: bool,
    pub gpu_max_samples: u32,
    pub last_error: Option<String>,
    /// Where the audio clock reads from: "timestamp", "written" or empty without audio.
    pub audio_clock: String,
    /// Audio streams opened since the player started, and the slowest open (diagnostics).
    pub audio_opens: u32,
    pub audio_open_ms_max: f64,
    /// Elements in the document the player last received (diagnostics).
    pub document_elements: u32,
    /// Revision of that document (diagnostics: tells which version is on screen).
    pub document_revision: u64,
    /// Expressions that failed on the last frame: `<element id>: <message>`.
    pub expression_errors: Vec<String>,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rolling_window_and_percentiles() {
        let mut f = FrameTimes::default();
        for i in 0..300 {
            f.push(i as f32);
        }
        assert_eq!(f.len(), 240);
        assert_eq!(f.percentile(0.0), 60.0);
        assert_eq!(f.percentile(100.0), 299.0);
        assert!((f.mean() - 179.5).abs() < 1e-3);
    }
}
