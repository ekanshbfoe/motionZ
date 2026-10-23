//! Preview proxies (PLAN.md §2.5): smaller, keyframe-dense copies of heavy sources so weak
//! devices scrub and play smoothly. Export always reads the original.

use std::collections::BTreeMap;

use mz_model::{MediaItem, MediaKind};

/// Short side (px) of generated proxies.
pub const PROXY_SHORT_SIDE: u32 = 720;
/// Key frame interval for proxies: dense so seeks decode few frames.
pub const PROXY_KEY_FRAME_SECONDS: f32 = 0.5;

/// Why a source gets a proxy, or `None` when it plays well enough as is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ProxyReason {
    /// Larger than the device's comfortable decode size.
    TooLarge,
    /// HDR sources need tone mapping that is costly per preview frame.
    Hdr,
    /// No hardware decoder for this codec.
    NoHardwareDecoder,
}

/// Decides whether `item` needs a proxy on a device that previews comfortably up to
/// `max_short_side` px and has hardware decoders for `hw_mimes`.
pub fn proxy_reason(
    item: &MediaItem,
    max_short_side: u32,
    hw_mimes: &[&str],
) -> Option<ProxyReason> {
    if item.kind != MediaKind::Video {
        return None;
    }
    let short = item
        .width
        .zip(item.height)
        .map(|(w, h)| w.min(h))
        .unwrap_or(0);
    if !hw_mimes.iter().any(|m| *m == item.mime) {
        return Some(ProxyReason::NoHardwareDecoder);
    }
    if item.hdr {
        return Some(ProxyReason::Hdr);
    }
    (short > max_short_side).then_some(ProxyReason::TooLarge)
}

/// Proxy output size for a source of `w × h`, keeping aspect and even dimensions.
pub fn proxy_size(w: u32, h: u32, short_side: u32) -> (u32, u32) {
    let short = w.min(h).max(1);
    if short <= short_side {
        return (w & !1, h & !1);
    }
    let k = short_side as f64 / short as f64;
    let even = |v: f64| ((v.round() as u32) & !1).max(2);
    (even(w as f64 * k), even(h as f64 * k))
}

/// On-disk proxies keyed by source content hash, evicted least-recently-used beyond a byte budget.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ProxyIndex {
    entries: BTreeMap<String, ProxyEntry>,
    clock: u64,
}

#[derive(Clone, Debug, PartialEq)]
pub struct ProxyEntry {
    pub file: String,
    pub bytes: u64,
    last_used: u64,
}

impl ProxyIndex {
    pub fn get(&mut self, sha256: &str) -> Option<&ProxyEntry> {
        self.clock += 1;
        let c = self.clock;
        self.entries.get_mut(sha256).map(|e| {
            e.last_used = c;
            &*e
        })
    }

    /// Records a new proxy and returns the files to delete to stay within `budget` bytes.
    pub fn insert(&mut self, sha256: &str, file: String, bytes: u64, budget: u64) -> Vec<String> {
        self.clock += 1;
        self.entries.insert(
            sha256.to_owned(),
            ProxyEntry {
                file,
                bytes,
                last_used: self.clock,
            },
        );
        let mut evicted = Vec::new();
        while self.total_bytes() > budget && self.entries.len() > 1 {
            let oldest = self
                .entries
                .iter()
                .min_by_key(|(_, e)| e.last_used)
                .map(|(k, _)| k.clone())
                .unwrap();
            if oldest == sha256 {
                break;
            }
            if let Some(e) = self.entries.remove(&oldest) {
                evicted.push(e.file);
            }
        }
        evicted
    }

    pub fn total_bytes(&self) -> u64 {
        self.entries.values().map(|e| e.bytes).sum()
    }

    pub fn len(&self) -> usize {
        self.entries.len()
    }

    pub fn is_empty(&self) -> bool {
        self.entries.is_empty()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::Id;

    fn video(w: u32, h: u32, mime: &str, hdr: bool) -> MediaItem {
        MediaItem {
            id: Id::from_u128(1),
            kind: MediaKind::Video,
            sha256: "x".into(),
            name: "v.mp4".into(),
            mime: mime.into(),
            byte_len: 1,
            width: Some(w),
            height: Some(h),
            rotation: 0,
            duration_ms: Some(1000),
            frame_rate: None,
            has_audio: false,
            hdr,
        }
    }

    #[test]
    fn decides_by_size_codec_and_hdr() {
        let hw = ["video/avc", "video/hevc"];
        assert_eq!(
            proxy_reason(&video(1920, 1080, "video/avc", false), 1080, &hw),
            None
        );
        assert_eq!(
            proxy_reason(&video(3840, 2160, "video/avc", false), 1080, &hw),
            Some(ProxyReason::TooLarge)
        );
        assert_eq!(
            proxy_reason(&video(1280, 720, "video/av01", false), 1080, &hw),
            Some(ProxyReason::NoHardwareDecoder)
        );
        assert_eq!(
            proxy_reason(&video(1920, 1080, "video/hevc", true), 2160, &hw),
            Some(ProxyReason::Hdr)
        );
        let mut img = video(8000, 6000, "image/jpeg", false);
        img.kind = MediaKind::Image;
        assert_eq!(proxy_reason(&img, 720, &hw), None);
    }

    #[test]
    fn sizes_keep_aspect_and_parity() {
        assert_eq!(proxy_size(3840, 2160, 720), (1280, 720));
        assert_eq!(proxy_size(1080, 1920, 720), (720, 1280));
        assert_eq!(proxy_size(1001, 3001, 720), (720, 2158));
        assert_eq!(proxy_size(640, 360, 720), (640, 360));
    }

    #[test]
    fn index_evicts_least_recently_used() {
        let mut ix = ProxyIndex::default();
        assert!(ix.insert("a", "a.mp4".into(), 40, 100).is_empty());
        assert!(ix.insert("b", "b.mp4".into(), 40, 100).is_empty());
        ix.get("a");
        let ev = ix.insert("c", "c.mp4".into(), 40, 100);
        assert_eq!(ev, vec!["b.mp4".to_string()]);
        assert_eq!(ix.len(), 2);
        assert!(ix.get("a").is_some() && ix.get("b").is_none());
        assert_eq!(ix.total_bytes(), 80);
    }
}
