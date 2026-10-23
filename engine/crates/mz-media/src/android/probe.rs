use std::path::Path;

use crate::android::ndkmedia::{Extractor, MediaError};
use crate::info::{MediaInfo, TrackInfo, TrackKind};

/// HLG (7) and ST 2084/PQ (6) transfers in MediaFormat's `color-transfer`.
const TRANSFER_ST2084: i32 = 6;
const TRANSFER_HLG: i32 = 7;

pub fn probe(path: &Path) -> Result<MediaInfo, MediaError> {
    let ex = Extractor::open(path)?;
    let mut info = MediaInfo::default();
    for i in 0..ex.track_count() {
        let Some(mut f) = ex.track_format(i) else {
            continue;
        };
        let mime = f.str("mime").unwrap_or_default().to_owned();
        let duration_us = f.i64("durationUs").unwrap_or(0);
        info.duration_us = info.duration_us.max(duration_us);
        let transfer = f.i32("color-transfer").unwrap_or(0);
        info.tracks.push(TrackInfo {
            index: i,
            kind: TrackKind::from_mime(&mime),
            duration_us,
            width: f.i32("width").unwrap_or(0).max(0) as u32,
            height: f.i32("height").unwrap_or(0).max(0) as u32,
            rotation: f.i32("rotation-degrees").unwrap_or(0).rem_euclid(360) as u16,
            frame_rate: f
                .i32("frame-rate")
                .map(|v| v as f64)
                .or_else(|| f.f32("frame-rate").map(|v| v as f64)),
            sample_rate: f.i32("sample-rate").map(|v| v as u32),
            channels: f.i32("channel-count").map(|v| v as u32),
            bitrate: f.i32("bitrate").map(|v| v as u32),
            hdr: transfer == TRANSFER_ST2084 || transfer == TRANSFER_HLG,
            mime,
        });
    }
    Ok(info)
}
