//! Matroska and WebM: EBML header, segment info, tracks, clusters of blocks (buffered so each
//! cluster's size is known), cues for video key frames, and the segment size and duration
//! patched at the end. Alpha video carries the alpha frame of each block in `BlockAdditions`
//! (`BlockAddID` 1), as browsers and FFmpeg read it.

use std::io::{Seek, SeekFrom, Write};

use crate::EncodeError;

/// What a track carries.
#[derive(Clone, Debug, PartialEq)]
pub enum TrackKind {
    Video {
        width: u32,
        height: u32,
        alpha: bool,
    },
    Audio {
        rate: u32,
        channels: u32,
    },
}

#[derive(Clone, Debug, PartialEq)]
pub struct Track {
    pub kind: TrackKind,
    /// `V_VP9`, `V_AV1`, `V_MPEG4/ISO/AVC`, `V_MPEGH/ISO/HEVC`, `A_AAC`, `A_OPUS`, …
    pub codec: String,
    pub private: Option<Vec<u8>>,
    /// Nanoseconds the decoder must skip (Opus pre-skip).
    pub codec_delay_ns: u64,
}

mod id {
    pub const EBML: u32 = 0x1A45DFA3;
    pub const EBML_VERSION: u32 = 0x4286;
    pub const EBML_READ_VERSION: u32 = 0x42F7;
    pub const EBML_MAX_ID: u32 = 0x42F2;
    pub const EBML_MAX_SIZE: u32 = 0x42F3;
    pub const DOC_TYPE: u32 = 0x4282;
    pub const DOC_TYPE_VERSION: u32 = 0x4287;
    pub const DOC_TYPE_READ_VERSION: u32 = 0x4285;
    pub const SEGMENT: u32 = 0x18538067;
    pub const INFO: u32 = 0x1549A966;
    pub const TIMECODE_SCALE: u32 = 0x2AD7B1;
    pub const DURATION: u32 = 0x4489;
    pub const MUXING_APP: u32 = 0x4D80;
    pub const WRITING_APP: u32 = 0x5741;
    pub const TRACKS: u32 = 0x1654AE6B;
    pub const TRACK_ENTRY: u32 = 0xAE;
    pub const TRACK_NUMBER: u32 = 0xD7;
    pub const TRACK_UID: u32 = 0x73C5;
    pub const TRACK_TYPE: u32 = 0x83;
    pub const FLAG_LACING: u32 = 0x9C;
    pub const CODEC_ID: u32 = 0x86;
    pub const CODEC_PRIVATE: u32 = 0x63A2;
    pub const CODEC_DELAY: u32 = 0x56AA;
    pub const MAX_BLOCK_ADDITION_ID: u32 = 0x55EE;
    pub const VIDEO: u32 = 0xE0;
    pub const PIXEL_WIDTH: u32 = 0xB0;
    pub const PIXEL_HEIGHT: u32 = 0xBA;
    pub const ALPHA_MODE: u32 = 0x53C0;
    pub const AUDIO: u32 = 0xE1;
    pub const SAMPLING_FREQUENCY: u32 = 0xB5;
    pub const CHANNELS: u32 = 0x9F;
    pub const CLUSTER: u32 = 0x1F43B675;
    pub const TIMECODE: u32 = 0xE7;
    pub const SIMPLE_BLOCK: u32 = 0xA3;
    pub const BLOCK_GROUP: u32 = 0xA0;
    pub const BLOCK: u32 = 0xA1;
    pub const REFERENCE_BLOCK: u32 = 0xFB;
    pub const BLOCK_ADDITIONS: u32 = 0x75A1;
    pub const BLOCK_MORE: u32 = 0xA6;
    pub const BLOCK_ADD_ID: u32 = 0xEE;
    pub const BLOCK_ADDITIONAL: u32 = 0xA5;
    pub const CUES: u32 = 0x1C53BB6B;
    pub const CUE_POINT: u32 = 0xBB;
    pub const CUE_TIME: u32 = 0xB3;
    pub const CUE_TRACK_POSITIONS: u32 = 0xB7;
    pub const CUE_TRACK: u32 = 0xF7;
    pub const CUE_CLUSTER_POSITION: u32 = 0xF1;
}

fn put_id(out: &mut Vec<u8>, id: u32) {
    let b = id.to_be_bytes();
    let skip = b.iter().take_while(|&&x| x == 0).count();
    out.extend_from_slice(&b[skip..]);
}

fn put_size(out: &mut Vec<u8>, size: u64) {
    // The shortest EBML varint that holds `size` (all-ones values are reserved).
    let mut len = 1;
    while len < 8 && size >= (1u64 << (7 * len)) - 1 {
        len += 1;
    }
    let v = size | (1u64 << (7 * len));
    out.extend_from_slice(&v.to_be_bytes()[8 - len..]);
}

fn element(out: &mut Vec<u8>, id: u32, body: &[u8]) {
    put_id(out, id);
    put_size(out, body.len() as u64);
    out.extend_from_slice(body);
}

fn uint(out: &mut Vec<u8>, id: u32, v: u64) {
    let b = v.to_be_bytes();
    let skip = b.iter().take_while(|&&x| x == 0).count().min(7);
    element(out, id, &b[skip..]);
}

fn float(out: &mut Vec<u8>, id: u32, v: f64) {
    element(out, id, &v.to_be_bytes());
}

fn string(out: &mut Vec<u8>, id: u32, s: &str) {
    element(out, id, s.as_bytes());
}

struct Block {
    track: usize,
    time_ms: i64,
    keyframe: bool,
    data: Vec<u8>,
    alpha: Option<Vec<u8>>,
}

pub struct MkvWriter<W: Write + Seek> {
    out: W,
    tracks: Vec<Track>,
    /// Offset of the segment's data start, of its 8-byte size, and of the duration value.
    segment_data: u64,
    duration_at: u64,
    cluster: Vec<Block>,
    cluster_time: i64,
    cues: Vec<(i64, usize, u64)>,
    end_ms: i64,
    last_key_ms: Vec<i64>,
}

const MAX_CLUSTER_MS: i64 = 5000;

impl<W: Write + Seek> MkvWriter<W> {
    /// `webm` writes the WebM doc type (VP8/VP9/AV1 with Opus/Vorbis only).
    pub fn new(mut out: W, webm: bool, tracks: Vec<Track>) -> Result<Self, EncodeError> {
        let mut h = Vec::new();
        let mut ebml = Vec::new();
        uint(&mut ebml, id::EBML_VERSION, 1);
        uint(&mut ebml, id::EBML_READ_VERSION, 1);
        uint(&mut ebml, id::EBML_MAX_ID, 4);
        uint(&mut ebml, id::EBML_MAX_SIZE, 8);
        string(
            &mut ebml,
            id::DOC_TYPE,
            if webm { "webm" } else { "matroska" },
        );
        uint(&mut ebml, id::DOC_TYPE_VERSION, 4);
        uint(&mut ebml, id::DOC_TYPE_READ_VERSION, 2);
        element(&mut h, id::EBML, &ebml);
        // Segment with an 8-byte size patched in `finish`.
        put_id(&mut h, id::SEGMENT);
        h.extend_from_slice(&[0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);
        let segment_data = h.len() as u64;
        let mut info = Vec::new();
        uint(&mut info, id::TIMECODE_SCALE, 1_000_000);
        string(&mut info, id::MUXING_APP, "motionZ");
        string(&mut info, id::WRITING_APP, "motionZ");
        put_id(&mut info, id::DURATION);
        put_size(&mut info, 8);
        let duration_in_info = info.len();
        info.extend_from_slice(&0f64.to_be_bytes());
        put_id(&mut h, id::INFO);
        put_size(&mut h, info.len() as u64);
        let duration_at = (h.len() + duration_in_info) as u64;
        h.extend_from_slice(&info);
        let mut tr = Vec::new();
        for (i, t) in tracks.iter().enumerate() {
            let mut e = Vec::new();
            uint(&mut e, id::TRACK_NUMBER, i as u64 + 1);
            uint(&mut e, id::TRACK_UID, i as u64 + 1);
            uint(
                &mut e,
                id::TRACK_TYPE,
                match t.kind {
                    TrackKind::Video { .. } => 1,
                    TrackKind::Audio { .. } => 2,
                },
            );
            uint(&mut e, id::FLAG_LACING, 0);
            string(&mut e, id::CODEC_ID, &t.codec);
            if let Some(p) = &t.private {
                element(&mut e, id::CODEC_PRIVATE, p);
            }
            if t.codec_delay_ns > 0 {
                uint(&mut e, id::CODEC_DELAY, t.codec_delay_ns);
            }
            match t.kind {
                TrackKind::Video {
                    width,
                    height,
                    alpha,
                } => {
                    if alpha {
                        uint(&mut e, id::MAX_BLOCK_ADDITION_ID, 1);
                    }
                    let mut v = Vec::new();
                    uint(&mut v, id::PIXEL_WIDTH, width as u64);
                    uint(&mut v, id::PIXEL_HEIGHT, height as u64);
                    if alpha {
                        uint(&mut v, id::ALPHA_MODE, 1);
                    }
                    element(&mut e, id::VIDEO, &v);
                }
                TrackKind::Audio { rate, channels } => {
                    let mut a = Vec::new();
                    float(&mut a, id::SAMPLING_FREQUENCY, rate as f64);
                    uint(&mut a, id::CHANNELS, channels as u64);
                    element(&mut e, id::AUDIO, &a);
                }
            }
            element(&mut tr, id::TRACK_ENTRY, &e);
        }
        element(&mut h, id::TRACKS, &tr);
        out.write_all(&h)?;
        let n = tracks.len();
        Ok(MkvWriter {
            out,
            tracks,
            segment_data,
            duration_at,
            cluster: Vec::new(),
            cluster_time: 0,
            cues: Vec::new(),
            end_ms: 0,
            last_key_ms: vec![0; n],
        })
    }

    /// Adds one frame. `track` indexes the tracks given to [`new`](Self::new); `alpha` is the
    /// matching alpha-plane frame for an alpha video track. Frames of a track must come in
    /// presentation order.
    pub fn write(
        &mut self,
        track: usize,
        pts_us: i64,
        duration_us: i64,
        keyframe: bool,
        data: &[u8],
        alpha: Option<&[u8]>,
    ) -> Result<(), EncodeError> {
        let t = pts_us.div_euclid(1000);
        let video = matches!(self.tracks[track].kind, TrackKind::Video { .. });
        let start_new = self.cluster.is_empty()
            || (video && keyframe)
            || t - self.cluster_time >= MAX_CLUSTER_MS
            || t - self.cluster_time > i16::MAX as i64;
        if start_new {
            self.flush_cluster()?;
            self.cluster_time = t;
        }
        self.end_ms = self.end_ms.max((pts_us + duration_us).div_euclid(1000));
        self.cluster.push(Block {
            track,
            time_ms: t,
            keyframe,
            data: data.to_vec(),
            alpha: alpha.map(|a| a.to_vec()),
        });
        Ok(())
    }

    fn flush_cluster(&mut self) -> Result<(), EncodeError> {
        if self.cluster.is_empty() {
            return Ok(());
        }
        let pos = self.out.stream_position()? - self.segment_data;
        let mut body = Vec::new();
        uint(&mut body, id::TIMECODE, self.cluster_time.max(0) as u64);
        for b in std::mem::take(&mut self.cluster) {
            let rel =
                (b.time_ms - self.cluster_time).clamp(i16::MIN as i64, i16::MAX as i64) as i16;
            let mut block = Vec::with_capacity(b.data.len() + 4);
            put_size(&mut block, b.track as u64 + 1);
            block.extend_from_slice(&rel.to_be_bytes());
            let video = matches!(self.tracks[b.track].kind, TrackKind::Video { .. });
            if b.keyframe && video {
                self.cues.push((b.time_ms, b.track, pos));
            }
            match &b.alpha {
                None => {
                    block.push(if b.keyframe { 0x80 } else { 0 });
                    block.extend_from_slice(&b.data);
                    element(&mut body, id::SIMPLE_BLOCK, &block);
                }
                Some(a) => {
                    block.push(0);
                    block.extend_from_slice(&b.data);
                    let mut g = Vec::new();
                    element(&mut g, id::BLOCK, &block);
                    let mut more = Vec::new();
                    uint(&mut more, id::BLOCK_ADD_ID, 1);
                    element(&mut more, id::BLOCK_ADDITIONAL, a);
                    let mut adds = Vec::new();
                    element(&mut adds, id::BLOCK_MORE, &more);
                    element(&mut g, id::BLOCK_ADDITIONS, &adds);
                    if !b.keyframe {
                        // References the previous key frame (relative time, negative).
                        let r = (self.last_key_ms[b.track] - b.time_ms).min(-1);
                        let bytes = r.to_be_bytes();
                        element(&mut g, id::REFERENCE_BLOCK, &bytes[6..]);
                    }
                    element(&mut body, id::BLOCK_GROUP, &g);
                }
            }
            if b.keyframe {
                self.last_key_ms[b.track] = b.time_ms;
            }
        }
        let mut c = Vec::with_capacity(body.len() + 12);
        element(&mut c, id::CLUSTER, &body);
        self.out.write_all(&c)?;
        Ok(())
    }

    pub fn finish(mut self) -> Result<W, EncodeError> {
        self.flush_cluster()?;
        let mut cues = Vec::new();
        for (t, track, pos) in &self.cues {
            let mut p = Vec::new();
            uint(&mut p, id::CUE_TIME, (*t).max(0) as u64);
            let mut tp = Vec::new();
            uint(&mut tp, id::CUE_TRACK, *track as u64 + 1);
            uint(&mut tp, id::CUE_CLUSTER_POSITION, *pos);
            element(&mut p, id::CUE_TRACK_POSITIONS, &tp);
            element(&mut cues, id::CUE_POINT, &p);
        }
        if !cues.is_empty() {
            let mut c = Vec::new();
            element(&mut c, id::CUES, &cues);
            self.out.write_all(&c)?;
        }
        let end = self.out.stream_position()?;
        let size = end - self.segment_data;
        self.out.seek(SeekFrom::Start(self.segment_data - 8))?;
        self.out.write_all(&(size | (1u64 << 56)).to_be_bytes())?;
        self.out.seek(SeekFrom::Start(self.duration_at))?;
        self.out.write_all(&(self.end_ms as f64).to_be_bytes())?;
        self.out.seek(SeekFrom::Start(end))?;
        Ok(self.out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn varints_use_the_shortest_form() {
        let mut v = Vec::new();
        put_size(&mut v, 5);
        assert_eq!(v, [0x85]);
        v.clear();
        put_size(&mut v, 127);
        assert_eq!(
            v,
            [0x40, 0x7F],
            "0x7F alone would be the reserved unknown size"
        );
        v.clear();
        put_size(&mut v, 300);
        assert_eq!(v, [0x41, 0x2C]);
    }
}
