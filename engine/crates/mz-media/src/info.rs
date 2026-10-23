/// What a media file contains.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct MediaInfo {
    pub duration_us: i64,
    pub tracks: Vec<TrackInfo>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TrackKind {
    Video,
    Audio,
    Other,
}

#[derive(Clone, Debug, PartialEq)]
pub struct TrackInfo {
    pub index: usize,
    pub kind: TrackKind,
    pub mime: String,
    pub duration_us: i64,
    pub width: u32,
    pub height: u32,
    /// Clockwise display rotation in degrees.
    pub rotation: u16,
    pub frame_rate: Option<f64>,
    pub sample_rate: Option<u32>,
    pub channels: Option<u32>,
    pub bitrate: Option<u32>,
    /// HLG or PQ transfer: high dynamic range content.
    pub hdr: bool,
}

impl MediaInfo {
    pub fn video(&self) -> Option<&TrackInfo> {
        self.tracks.iter().find(|t| t.kind == TrackKind::Video)
    }

    pub fn audio(&self) -> Option<&TrackInfo> {
        self.tracks.iter().find(|t| t.kind == TrackKind::Audio)
    }

    /// Display size after rotation.
    pub fn display_size(&self) -> Option<(u32, u32)> {
        self.video().map(|v| {
            if v.rotation % 180 == 90 {
                (v.height, v.width)
            } else {
                (v.width, v.height)
            }
        })
    }
}

impl TrackKind {
    pub fn from_mime(mime: &str) -> TrackKind {
        if mime.starts_with("video/") {
            TrackKind::Video
        } else if mime.starts_with("audio/") {
            TrackKind::Audio
        } else {
            TrackKind::Other
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rotated_display_size() {
        let t = TrackInfo {
            index: 0,
            kind: TrackKind::Video,
            mime: "video/avc".into(),
            duration_us: 1,
            width: 1920,
            height: 1080,
            rotation: 90,
            frame_rate: Some(30.0),
            sample_rate: None,
            channels: None,
            bitrate: None,
            hdr: false,
        };
        let info = MediaInfo {
            duration_us: 1,
            tracks: vec![t],
        };
        assert_eq!(info.display_size(), Some((1080, 1920)));
        assert_eq!(TrackKind::from_mime("audio/mp4a-latm"), TrackKind::Audio);
    }
}
