//! Where MediaCodec output goes (ADR-0017): `AMediaMuxer` for MP4 and M4A, the Rust MOV and
//! Matroska/WebM writers otherwise. Every container starts once each expected track has its
//! format; samples produced before that wait.

use std::collections::BTreeMap;
use std::fs::File;
use std::io::{BufWriter, Write};
use std::path::Path;

use mz_encode::mkv::{MkvWriter, Track, TrackKind};
use mz_encode::mov::{MovCodec, MovTrack, MovWriter};
use mz_encode::nal;
use mz_media::android::ndkmedia::{Muxer, BUFFER_FLAG_KEY_FRAME};
use ndk::media::media_format::MediaFormat;

use crate::format::Container;
use crate::{err, ExportError};

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Kind {
    Video = 0,
    Audio = 1,
}

/// A track format copied out of MediaCodec's output format.
struct Fmt {
    mime: String,
    csd: [Option<Vec<u8>>; 3],
    width: u32,
    height: u32,
    rate: u32,
    channels: u32,
}

impl Fmt {
    fn from(f: &MediaFormat, mime: &str) -> Self {
        let mime = mime.to_owned();
        let csd = ["csd-0", "csd-1", "csd-2"].map(|k| f.buffer(k).map(<[u8]>::to_vec));
        let n = |k: &str| f.i32(k).unwrap_or(0).max(0) as u32;
        Fmt {
            mime,
            csd,
            width: n("width"),
            height: n("height"),
            rate: n("sample-rate"),
            channels: n("channel-count"),
        }
    }

    fn hevc(&self) -> bool {
        self.mime == "video/hevc"
    }

    fn annexb(&self) -> bool {
        matches!(self.mime.as_str(), "video/avc" | "video/hevc")
    }

    fn parameter_sets(&self) -> Vec<(u8, &[u8])> {
        let parts: Vec<&[u8]> = self.csd.iter().flatten().map(Vec::as_slice).collect();
        nal::parameter_sets(&parts, self.hevc())
    }

    fn mov_track(&self) -> Result<MovTrack, ExportError> {
        let codec = match self.mime.as_str() {
            "video/avc" => MovCodec::Avc(nal::avcc(&self.parameter_sets()).ok_or_else(no_config)?),
            "video/hevc" => {
                MovCodec::Hevc(nal::hvcc(&self.parameter_sets()).ok_or_else(no_config)?)
            }
            "audio/mp4a-latm" => MovCodec::Aac(self.csd[0].clone().ok_or_else(no_config)?),
            m => return Err(ExportError(format!("{m} cannot go in MOV"))),
        };
        Ok(MovTrack {
            codec,
            width: self.width,
            height: self.height,
            rate: self.rate,
            channels: self.channels as u16,
        })
    }

    fn mkv_track(&self) -> Result<Track, ExportError> {
        let video = TrackKind::Video {
            width: self.width,
            height: self.height,
            alpha: false,
        };
        let audio = TrackKind::Audio {
            rate: self.rate,
            channels: self.channels,
        };
        let (kind, codec, private) = match self.mime.as_str() {
            "video/avc" => (
                video,
                "V_MPEG4/ISO/AVC",
                Some(nal::avcc(&self.parameter_sets()).ok_or_else(no_config)?),
            ),
            "video/hevc" => (
                video,
                "V_MPEGH/ISO/HEVC",
                Some(nal::hvcc(&self.parameter_sets()).ok_or_else(no_config)?),
            ),
            "video/x-vnd.on2.vp9" => (video, "V_VP9", None),
            "video/av01" => (video, "V_AV1", self.csd[0].clone()),
            "audio/mp4a-latm" => (audio, "A_AAC", self.csd[0].clone()),
            "audio/opus" => (audio, "A_OPUS", self.csd[0].clone()),
            m => return Err(ExportError(format!("{m} cannot go in Matroska"))),
        };
        // Opus: csd-1 is the pre-skip in nanoseconds.
        let codec_delay_ns = match (&self.csd[1], self.mime.as_str()) {
            (Some(b), "audio/opus") if b.len() >= 8 => {
                u64::from_le_bytes(b[..8].try_into().unwrap())
            }
            _ => 0,
        };
        Ok(Track {
            kind,
            codec: codec.into(),
            private,
            codec_delay_ns,
        })
    }
}

struct Sample {
    kind: Kind,
    data: Vec<u8>,
    pts: i64,
    flags: u32,
    alpha: Option<Vec<u8>>,
}

#[derive(Default)]
struct Pairs {
    color: BTreeMap<i64, (Vec<u8>, u32)>,
    alpha: BTreeMap<i64, Vec<u8>>,
}

fn no_config() -> ExportError {
    ExportError("encoder gave no codec configuration".into())
}

enum Backend {
    Media {
        muxer: Muxer,
        tracks: [Option<usize>; 2],
    },
    Mov(MovWriter<BufWriter<File>>),
    Mkv(MkvWriter<BufWriter<File>>),
    /// A Rust container waiting for its track formats.
    Waiting,
}

pub(crate) struct Mux {
    container: Container,
    file: Option<File>,
    backend: Backend,
    formats: [Option<Fmt>; 2],
    /// Writer track index per kind (Rust containers).
    index: [Option<usize>; 2],
    needed: [bool; 2],
    started: bool,
    pending: Vec<Sample>,
    /// Transparent video: colour and alpha frames waiting for their partner (by pts).
    alpha: Option<Pairs>,
    pub(crate) eos: [bool; 2],
    /// Leading audio access units still to drop (AAC priming), and the shift for the rest.
    pub(crate) audio_skip: u32,
    pub(crate) audio_shift_us: i64,
    /// Nominal sample durations and the encoders' MIME types per kind.
    frame_us: [i64; 2],
    mimes: [String; 2],
}

impl Mux {
    pub(crate) fn new(
        container: Container,
        path: &Path,
        needed: [bool; 2],
        frame_us: [i64; 2],
        mimes: [&str; 2],
    ) -> Result<Self, ExportError> {
        let (backend, file) = match container {
            Container::Mp4 => (
                Backend::Media {
                    muxer: Muxer::mp4(path).map_err(err("muxer"))?,
                    tracks: [None, None],
                },
                None,
            ),
            _ => (Backend::Waiting, Some(File::create(path)?)),
        };
        Ok(Mux {
            container,
            file,
            backend,
            formats: [None, None],
            index: [None, None],
            needed,
            started: false,
            pending: Vec::new(),
            alpha: None,
            eos: [!needed[0], !needed[1]],
            audio_skip: 0,
            audio_shift_us: 0,
            frame_us,
            mimes: mimes.map(str::to_owned),
        })
    }

    /// Video frames get an alpha frame each ([`write_alpha`](Self::write_alpha)); Matroska only.
    pub(crate) fn with_alpha(mut self) -> Self {
        self.alpha = Some(Pairs::default());
        self
    }

    pub(crate) fn add(&mut self, kind: Kind, f: &MediaFormat) -> Result<(), ExportError> {
        match &mut self.backend {
            Backend::Media { muxer, tracks } => {
                tracks[kind as usize] = Some(muxer.add_track(f).map_err(err("add track"))?);
            }
            _ => self.formats[kind as usize] = Some(Fmt::from(f, &self.mimes[kind as usize])),
        }
        let ready = (0..2).all(|k| {
            !self.needed[k]
                || match &self.backend {
                    Backend::Media { tracks, .. } => tracks[k].is_some(),
                    _ => self.formats[k].is_some(),
                }
        });
        if ready && !self.started {
            self.start()?;
        }
        Ok(())
    }

    fn start(&mut self) -> Result<(), ExportError> {
        match &mut self.backend {
            Backend::Media { muxer, .. } => muxer.start().map_err(err("muxer start"))?,
            _ => {
                let file = BufWriter::new(
                    self.file
                        .take()
                        .ok_or_else(|| ExportError("no file".into()))?,
                );
                let present: Vec<(usize, &Fmt)> = (0..2)
                    .filter(|&k| self.needed[k])
                    .filter_map(|k| self.formats[k].as_ref().map(|f| (k, f)))
                    .collect();
                for (i, (k, _)) in present.iter().enumerate() {
                    self.index[*k] = Some(i);
                }
                let mkv_tracks = |alpha: bool| -> Result<Vec<Track>, ExportError> {
                    let mut tracks: Vec<Track> = present
                        .iter()
                        .map(|(_, f)| f.mkv_track())
                        .collect::<Result<_, _>>()?;
                    for t in &mut tracks {
                        if let TrackKind::Video { alpha: a, .. } = &mut t.kind {
                            *a = alpha;
                        }
                    }
                    Ok(tracks)
                };
                self.backend = match self.container {
                    Container::Mov => Backend::Mov(MovWriter::new(
                        file,
                        true,
                        present
                            .iter()
                            .map(|(_, f)| f.mov_track())
                            .collect::<Result<_, _>>()?,
                    )?),
                    c => Backend::Mkv(MkvWriter::new(
                        file,
                        c == Container::Webm,
                        mkv_tracks(self.alpha.is_some())?,
                    )?),
                };
            }
        }
        self.started = true;
        for p in std::mem::take(&mut self.pending) {
            self.put(p)?;
        }
        Ok(())
    }

    pub(crate) fn write(
        &mut self,
        kind: Kind,
        data: &[u8],
        pts: i64,
        flags: u32,
    ) -> Result<(), ExportError> {
        if let (Kind::Video, Some(p)) = (kind, &mut self.alpha) {
            p.color.insert(pts, (data.to_vec(), flags));
            return self.pair(false);
        }
        self.put(Sample {
            kind,
            data: data.to_vec(),
            pts,
            flags,
            alpha: None,
        })
    }

    /// The alpha frame for the video frame at `pts`.
    pub(crate) fn write_alpha(&mut self, data: &[u8], pts: i64) -> Result<(), ExportError> {
        if let Some(p) = &mut self.alpha {
            p.alpha.insert(pts, data.to_vec());
        }
        self.pair(false)
    }

    /// Writes colour frames whose alpha has arrived; `flush` also writes the rest without one.
    fn pair(&mut self, flush: bool) -> Result<(), ExportError> {
        loop {
            let Some(p) = &mut self.alpha else {
                return Ok(());
            };
            let Some((&ct, _)) = p.color.first_key_value() else {
                return Ok(());
            };
            let alpha = match p.alpha.first_key_value() {
                Some((&at, _)) if at == ct => p.alpha.pop_first().map(|x| x.1),
                // An alpha frame without a colour partner (should not happen): drop it.
                Some((&at, _)) if at < ct => {
                    p.alpha.pop_first();
                    continue;
                }
                _ if flush => None,
                _ => return Ok(()),
            };
            let (data, flags) = p.color.pop_first().unwrap().1;
            self.put(Sample {
                kind: Kind::Video,
                data,
                pts: ct,
                flags,
                alpha,
            })?;
        }
    }

    fn put(&mut self, s: Sample) -> Result<(), ExportError> {
        if !self.started {
            self.pending.push(s);
            return Ok(());
        }
        let (kind, data, pts, flags) = (s.kind, &s.data[..], s.pts, s.flags);
        let k = kind as usize;
        let key = kind == Kind::Audio || flags & BUFFER_FLAG_KEY_FRAME != 0;
        let dur = self.frame_us[k];
        let converted;
        let sample = match &self.formats[k] {
            Some(f) if f.annexb() => {
                converted = nal::to_length_prefixed(data, f.hevc());
                &converted[..]
            }
            _ => data,
        };
        match &mut self.backend {
            Backend::Media { muxer, tracks } => muxer
                .write(tracks[k].unwrap(), data, pts, flags)
                .map_err(err("write sample")),
            Backend::Mov(w) => Ok(w.write(self.index[k].unwrap(), pts, dur, key, sample)?),
            Backend::Mkv(w) => Ok(w.write(
                self.index[k].unwrap(),
                pts,
                dur,
                key,
                sample,
                s.alpha.as_deref(),
            )?),
            Backend::Waiting => Err(ExportError("container not started".into())),
        }
    }

    pub(crate) fn finish(mut self) -> Result<(), ExportError> {
        self.pair(true)?;
        match self.backend {
            Backend::Media { mut muxer, .. } => muxer.stop().map_err(err("muxer stop")),
            Backend::Mov(w) => Ok(w.finish()?.flush()?),
            Backend::Mkv(w) => Ok(w.finish()?.flush()?),
            Backend::Waiting => Err(ExportError("the encoders produced nothing".into())),
        }
    }
}
