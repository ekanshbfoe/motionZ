use mz_time::{FrameRate, Ms};

use crate::format::{ExportFormat, VideoCodec};

#[derive(Clone, Debug, PartialEq)]
pub struct ExportSettings {
    pub width: u32,
    pub height: u32,
    pub frame_rate: FrameRate,
    /// Timeline range `[start, end)` in ms.
    pub start: Ms,
    pub end: Ms,
    pub format: ExportFormat,
    /// Leaves the scene background out (formats with alpha only).
    pub transparent: bool,
    /// Bits per second; `None` picks [`ExportSettings::default_bitrate`].
    pub bitrate: Option<u32>,
    /// Seconds between key frames.
    pub key_frame_interval: f32,
    /// AAC bit rate for the audio track (when the project has audio).
    pub audio_bitrate: u32,
    /// A specific video encoder by its Android name (a software one when the default stalls);
    /// `None` lets the platform choose.
    pub encoder: Option<String>,
}

/// One frame to produce.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FrameJob {
    pub index: i64,
    /// Timeline time to render, ms (exact, fractional).
    pub time: f64,
    /// Presentation timestamp relative to the file start.
    pub pts_ns: i64,
}

impl ExportSettings {
    pub fn new(width: u32, height: u32, frame_rate: FrameRate, start: Ms, end: Ms) -> Self {
        ExportSettings {
            width,
            height,
            frame_rate,
            start,
            end,
            format: ExportFormat::default(),
            transparent: false,
            bitrate: None,
            key_frame_interval: 1.0,
            audio_bitrate: 192_000,
            encoder: None,
        }
    }

    /// Encoders need even dimensions; round down to the nearest even size (minimum 2).
    pub fn encoded_size(&self) -> (u32, u32) {
        ((self.width & !1).max(2), (self.height & !1).max(2))
    }

    pub fn frame_count(&self) -> i64 {
        self.frame_rate.frame_count(self.end - self.start)
    }

    /// The video codec (AVC for formats without one).
    pub fn codec(&self) -> VideoCodec {
        match self.format {
            ExportFormat::Video { codec, .. } => codec,
            _ => VideoCodec::Avc,
        }
    }

    /// About 0.12 bits per pixel per frame for AVC (HEVC needs ~40% less), clamped to 1–100 Mbit/s.
    pub fn default_bitrate(&self) -> u32 {
        let (w, h) = self.encoded_size();
        let bpp = self.codec().bits_per_pixel();
        let bits = w as f64 * h as f64 * self.frame_rate.as_f64() * bpp;
        bits.clamp(1e6, 100e6) as u32
    }

    /// Audio frames (at the mixer rate) covering the export range.
    pub fn audio_frames(&self, rate: u32) -> i64 {
        ((self.end - self.start) * rate as i64 + 999) / 1000
    }

    pub fn bitrate(&self) -> u32 {
        self.bitrate.unwrap_or_else(|| self.default_bitrate())
    }

    /// Every frame in order. Frame `n` renders the exact instant `start + n / fps` and is stamped
    /// with the same instant, so preview and export show identical frames at identical times.
    pub fn frames(&self) -> impl Iterator<Item = FrameJob> + '_ {
        let fr = self.frame_rate;
        (0..self.frame_count()).map(move |n| {
            let pts_ns = fr.frame_pts_ns(n);
            FrameJob {
                index: n,
                time: self.start as f64 + pts_ns as f64 / 1e6,
                pts_ns,
            }
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    #[test]
    fn thirty_fps_three_seconds() {
        let s = ExportSettings::new(1280, 720, FrameRate::FPS_30, 0, 3000);
        let f: Vec<_> = s.frames().collect();
        assert_eq!(f.len(), 90);
        assert_eq!(f[1].pts_ns, 33_333_333);
        assert!((f[1].time - 33.333333).abs() < 1e-6);
        assert_eq!(f[89].index, 89);
    }

    #[test]
    fn odd_sizes_round_down_and_bitrate_is_sane() {
        let s = ExportSettings::new(1081, 1921, FrameRate::FPS_30, 0, 1000);
        assert_eq!(s.encoded_size(), (1080, 1920));
        let b = s.default_bitrate();
        assert!((6_000_000..10_000_000).contains(&b), "{b}");
        let hevc = ExportSettings {
            format: ExportFormat::Video {
                container: crate::format::Container::Mp4,
                codec: VideoCodec::Hevc,
                ten_bit: false,
                alpha: false,
            },
            ..s
        };
        assert!(hevc.default_bitrate() < b);
    }

    proptest! {
        #[test]
        fn frames_match_the_preview_frame_mapping(start in 0i64..100_000, len in 1i64..20_000, which in 0usize..5) {
            let fr = [FrameRate::FPS_23_976, FrameRate::FPS_25, FrameRate::FPS_29_97, FrameRate::FPS_30, FrameRate::FPS_60][which];
            let s = ExportSettings::new(640, 360, fr, start, start + len);
            let mut last = -1;
            for job in s.frames() {
                prop_assert!(job.pts_ns > last);
                last = job.pts_ns;
                // The preview shows frame n for any ms within it: the planned instant must map back to n.
                prop_assert_eq!(fr.frame_at_pts_ns(job.pts_ns), job.index);
                prop_assert!(job.time >= start as f64 && job.time < (start + len) as f64);
            }
        }
    }
}
