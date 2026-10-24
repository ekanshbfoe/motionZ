//! What an export produces (ADR-0017): a video in a container, an animated image, an image
//! sequence, a still, or audio only. Shared by the planner, the encoders and the export screen.

use mz_time::Ms;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum VideoCodec {
    Avc,
    Hevc,
    Vp9,
    Av1,
}

impl VideoCodec {
    pub fn mime(self) -> &'static str {
        match self {
            VideoCodec::Avc => "video/avc",
            VideoCodec::Hevc => "video/hevc",
            VideoCodec::Vp9 => "video/x-vnd.on2.vp9",
            VideoCodec::Av1 => "video/av01",
        }
    }

    /// Bits per pixel per frame for good quality at default settings.
    pub fn bits_per_pixel(self) -> f64 {
        match self {
            VideoCodec::Avc => 0.12,
            VideoCodec::Hevc => 0.075,
            VideoCodec::Vp9 => 0.08,
            VideoCodec::Av1 => 0.06,
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            VideoCodec::Avc => "avc",
            VideoCodec::Hevc => "hevc",
            VideoCodec::Vp9 => "vp9",
            VideoCodec::Av1 => "av1",
        }
    }

    pub fn from_name(s: &str) -> Option<Self> {
        [Self::Avc, Self::Hevc, Self::Vp9, Self::Av1]
            .into_iter()
            .find(|c| c.name() == s)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Container {
    Mp4,
    Mov,
    Mkv,
    Webm,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum AudioFormat {
    Aac,
    Flac,
    Wav,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum StillFormat {
    Png,
    Jpeg { quality: u8 },
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ExportFormat {
    Video {
        container: Container,
        codec: VideoCodec,
        /// HEVC Main10.
        ten_bit: bool,
        /// Transparent background with an alpha plane (WebM VP9 only).
        alpha: bool,
    },
    Gif {
        global_palette: bool,
        dither: bool,
        /// `None` loops forever.
        repeat: Option<u16>,
    },
    /// Animated WebP; `loops` 0 = forever.
    Webp {
        loops: u16,
    },
    /// Zipped PNG frames (keeps transparency).
    PngSequence,
    /// One frame at `at_ms` on the timeline.
    Still {
        format: StillFormat,
        at_ms: Ms,
    },
    Audio(AudioFormat),
}

impl Default for ExportFormat {
    fn default() -> Self {
        ExportFormat::Video {
            container: Container::Mp4,
            codec: VideoCodec::Avc,
            ten_bit: false,
            alpha: false,
        }
    }
}

impl ExportFormat {
    pub fn extension(self) -> &'static str {
        match self {
            ExportFormat::Video { container, .. } => match container {
                Container::Mp4 => "mp4",
                Container::Mov => "mov",
                Container::Mkv => "mkv",
                Container::Webm => "webm",
            },
            ExportFormat::Gif { .. } => "gif",
            ExportFormat::Webp { .. } => "webp",
            ExportFormat::PngSequence => "zip",
            ExportFormat::Still {
                format: StillFormat::Png,
                ..
            } => "png",
            ExportFormat::Still { .. } => "jpg",
            ExportFormat::Audio(AudioFormat::Aac) => "m4a",
            ExportFormat::Audio(AudioFormat::Flac) => "flac",
            ExportFormat::Audio(AudioFormat::Wav) => "wav",
        }
    }

    pub fn mime(self) -> &'static str {
        match self.extension() {
            "mp4" => "video/mp4",
            "mov" => "video/quicktime",
            "mkv" => "video/x-matroska",
            "webm" => "video/webm",
            "gif" => "image/gif",
            "webp" => "image/webp",
            "zip" => "application/zip",
            "png" => "image/png",
            "jpg" => "image/jpeg",
            "m4a" => "audio/mp4",
            "flac" => "audio/flac",
            _ => "audio/wav",
        }
    }

    /// Whether the output can be transparent where the scene background is.
    pub fn supports_alpha(self) -> bool {
        match self {
            ExportFormat::Video { alpha, .. } => alpha,
            ExportFormat::Gif { .. } | ExportFormat::Webp { .. } | ExportFormat::PngSequence => {
                true
            }
            ExportFormat::Still { format, .. } => format == StillFormat::Png,
            ExportFormat::Audio(_) => false,
        }
    }

    pub fn has_video(self) -> bool {
        !matches!(self, ExportFormat::Audio(_))
    }

    /// Whether the format carries a sound track.
    pub fn has_audio(self) -> bool {
        matches!(self, ExportFormat::Video { .. } | ExportFormat::Audio(_))
    }

    /// Combinations the encoders cannot produce.
    pub fn validate(self) -> Result<(), String> {
        if let ExportFormat::Video {
            container,
            codec,
            ten_bit,
            alpha,
        } = self
        {
            let ok = match container {
                Container::Mp4 | Container::Mov => {
                    matches!(codec, VideoCodec::Avc | VideoCodec::Hevc)
                }
                Container::Webm => matches!(codec, VideoCodec::Vp9 | VideoCodec::Av1),
                Container::Mkv => true,
            };
            if !ok {
                return Err(format!("{} cannot go in {container:?}", codec.name()));
            }
            if ten_bit && codec != VideoCodec::Hevc {
                return Err("10-bit export is HEVC only".into());
            }
            if alpha && !(container == Container::Webm && codec == VideoCodec::Vp9) {
                return Err("transparent video is WebM VP9 only".into());
            }
        }
        if let ExportFormat::Still {
            format: StillFormat::Jpeg { quality },
            ..
        } = self
        {
            if !(1..=100).contains(&quality) {
                return Err("JPEG quality is 1..100".into());
            }
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validation_and_names() {
        let v = |container, codec, alpha| ExportFormat::Video {
            container,
            codec,
            ten_bit: false,
            alpha,
        };
        assert!(v(Container::Mp4, VideoCodec::Hevc, false)
            .validate()
            .is_ok());
        assert!(v(Container::Webm, VideoCodec::Avc, false)
            .validate()
            .is_err());
        assert!(v(Container::Webm, VideoCodec::Vp9, true).validate().is_ok());
        assert!(v(Container::Mkv, VideoCodec::Avc, true).validate().is_err());
        assert_eq!(v(Container::Mov, VideoCodec::Avc, false).extension(), "mov");
        assert_eq!(ExportFormat::Audio(AudioFormat::Flac).mime(), "audio/flac");
        assert!(ExportFormat::PngSequence.supports_alpha());
        assert_eq!(VideoCodec::from_name("vp9"), Some(VideoCodec::Vp9));
    }
}
