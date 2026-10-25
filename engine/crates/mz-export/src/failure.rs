//! Why an export failed, in terms the export screen can act on: a kind for the message and the
//! fixes worth offering, best first (P15 "Render Bay" failure screen).

use crate::format::{ExportFormat, VideoCodec};
use crate::plan::ExportSettings;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum FailureKind {
    Cancelled,
    /// The disk filled up.
    StorageFull,
    /// The encoder stopped producing output.
    EncoderStalled,
    /// The encoder refused the settings or would not start.
    EncoderSetup,
    /// Rendering or the GPU failed.
    Render,
    Unknown,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Fix {
    /// Export again with a software encoder (slower, works everywhere).
    SoftwareEncoder,
    /// Export again at 1080p.
    LowerTo1080p,
    /// Export again as H.264, the most compatible codec.
    SwitchToH264,
    FreeSpace,
    TryAgain,
}

impl FailureKind {
    pub fn name(self) -> &'static str {
        match self {
            FailureKind::Cancelled => "cancelled",
            FailureKind::StorageFull => "storageFull",
            FailureKind::EncoderStalled => "encoderStalled",
            FailureKind::EncoderSetup => "encoderSetup",
            FailureKind::Render => "render",
            FailureKind::Unknown => "unknown",
        }
    }
}

impl Fix {
    pub fn name(self) -> &'static str {
        match self {
            Fix::SoftwareEncoder => "softwareEncoder",
            Fix::LowerTo1080p => "lowerTo1080p",
            Fix::SwitchToH264 => "switchToH264",
            Fix::FreeSpace => "freeSpace",
            Fix::TryAgain => "tryAgain",
        }
    }
}

/// Classifies an export error `message` for an export with settings `s`.
pub fn classify(message: &str, s: &ExportSettings) -> (FailureKind, Vec<Fix>) {
    let m = message.to_ascii_lowercase();
    let has = |keys: &[&str]| keys.iter().any(|k| m.contains(k));
    let kind = if has(&["cancelled"]) {
        FailureKind::Cancelled
    } else if has(&["no space left", "os error 28", "enospc", "disk full"]) {
        FailureKind::StorageFull
    } else if has(&["did not finish", "stalled", "dequeue"]) {
        FailureKind::EncoderStalled
    } else if has(&[
        "configure",
        "start encoder",
        "start vp9",
        "input surface",
        "no vp9 encoder",
        "encoder:",
    ]) {
        FailureKind::EncoderSetup
    } else if has(&["render", "egl", "gpu", "swap", "read back", "target"]) {
        FailureKind::Render
    } else {
        FailureKind::Unknown
    };
    // The audio encoder's own setup failures: a software video encoder, a lower size or another
    // video codec would not change anything.
    let audio = has(&["configure audio", "start audio", "audio encoder"]);
    let mut fixes = Vec::new();
    match kind {
        FailureKind::Cancelled => {}
        FailureKind::StorageFull => fixes.push(Fix::FreeSpace),
        FailureKind::EncoderStalled | FailureKind::EncoderSetup => {
            if let (false, ExportFormat::Video { codec, alpha, .. }) = (audio, s.format) {
                // Transparent WebM already uses a software VP9 encoder.
                if s.encoder.is_none() && !alpha {
                    fixes.push(Fix::SoftwareEncoder);
                }
                let (w, h) = s.encoded_size();
                if w.min(h) > 1080 {
                    fixes.push(Fix::LowerTo1080p);
                }
                if codec != VideoCodec::Avc {
                    fixes.push(Fix::SwitchToH264);
                }
            }
            fixes.push(Fix::TryAgain);
        }
        FailureKind::Render => {
            let (w, h) = s.encoded_size();
            if w.min(h) > 1080 {
                fixes.push(Fix::LowerTo1080p);
            }
            fixes.push(Fix::TryAgain);
        }
        FailureKind::Unknown => fixes.push(Fix::TryAgain),
    }
    (kind, fixes)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::format::Container;
    use mz_time::FrameRate;

    #[test]
    fn audio_encoder_failures_offer_no_video_fixes() {
        let s = video(VideoCodec::Hevc, 3840, 2160);
        let (kind, fixes) = classify("configure audio: -10000", &s);
        assert_eq!(kind, FailureKind::EncoderSetup);
        assert_eq!(fixes, vec![Fix::TryAgain]);
        let (_, fixes) = classify("configure: -10000", &s);
        assert!(fixes.contains(&Fix::SoftwareEncoder));
    }

    fn video(codec: VideoCodec, w: u32, h: u32) -> ExportSettings {
        let mut s = ExportSettings::new(w, h, FrameRate::FPS_30, 0, 1000);
        s.format = ExportFormat::Video {
            container: Container::Mp4,
            codec,
            ten_bit: false,
            alpha: false,
        };
        s
    }

    #[test]
    fn stalled_4k_hevc_offers_software_then_smaller_then_h264() {
        let (k, f) = classify(
            "encoders did not finish",
            &video(VideoCodec::Hevc, 3840, 2160),
        );
        assert_eq!(k, FailureKind::EncoderStalled);
        assert_eq!(
            f,
            [
                Fix::SoftwareEncoder,
                Fix::LowerTo1080p,
                Fix::SwitchToH264,
                Fix::TryAgain
            ]
        );
        // Already on a named encoder at 1080p H.264: only trying again is left.
        let mut s = video(VideoCodec::Avc, 1920, 1080);
        s.encoder = Some("c2.android.avc.encoder".into());
        assert_eq!(
            classify("configure encoder: -10000", &s),
            (FailureKind::EncoderSetup, vec![Fix::TryAgain])
        );
    }

    #[test]
    fn other_failures() {
        let s = video(VideoCodec::Avc, 1080, 1920);
        assert_eq!(classify("cancelled", &s), (FailureKind::Cancelled, vec![]));
        assert_eq!(
            classify("No space left on device (os error 28)", &s).0,
            FailureKind::StorageFull
        );
        assert_eq!(classify("render: shader", &s).0, FailureKind::Render);
        assert_eq!(
            classify("something odd", &s),
            (FailureKind::Unknown, vec![Fix::TryAgain])
        );
    }
}
