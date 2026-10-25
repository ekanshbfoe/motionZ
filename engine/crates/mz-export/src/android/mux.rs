//! Where MediaCodec output goes (ADR-0017): every sample is appended to the export journal as it
//! arrives (so a killed export can resume), and the journal becomes the requested container at
//! the end ([`crate::remux`]).

use std::path::{Path, PathBuf};

use mz_media::android::ndkmedia::BUFFER_FLAG_KEY_FRAME;
use ndk::media::media_format::MediaFormat;

use crate::format::Container;
use crate::journal::{
    journal_path, JournalWriter, RecordKind, ResumePoint, TrackFormat, FLAG_KEY_FRAME,
};
use crate::ExportError;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Kind {
    Video = 0,
    Audio = 1,
}

/// Records between durable syncs of the journal.
const SYNC_EVERY: u32 = 60;

pub(crate) struct Mux {
    container: Container,
    out: PathBuf,
    journal: JournalWriter,
    key: u64,
    unsynced: u32,
    alpha: bool,
    pub(crate) eos: [bool; 2],
    /// Leading audio access units still to drop (AAC priming), and the shift for the rest.
    pub(crate) audio_skip: u32,
    pub(crate) audio_shift_us: i64,
    /// Presentation time of the latest video key frame written (or kept from a resumed journal).
    pub(crate) last_key_us: Option<i64>,
    /// Nominal sample durations and the encoders' MIME types per kind.
    frame_us: [i64; 2],
    mimes: [String; 2],
}

impl Mux {
    /// A journal for `key` next to `out`: a fresh one, or the existing one cut back to
    /// `resume.keep`.
    pub(crate) fn new(
        container: Container,
        out: &Path,
        needed: [bool; 2],
        frame_us: [i64; 2],
        mimes: [&str; 2],
        key: u64,
        resume: Option<ResumePoint>,
    ) -> Result<Self, ExportError> {
        let jp = journal_path(out);
        let journal = match resume {
            Some(r) => JournalWriter::resume(&jp, r.keep)?,
            None => JournalWriter::create(&jp, key)?,
        };
        Ok(Mux {
            container,
            out: out.to_path_buf(),
            journal,
            key,
            unsynced: 0,
            alpha: false,
            eos: [!needed[0], !needed[1]],
            audio_skip: 0,
            audio_shift_us: 0,
            last_key_us: resume.map(|r| r.video_pts_us),
            frame_us,
            mimes: mimes.map(str::to_owned),
        })
    }

    /// Video frames get an alpha frame each ([`write_alpha`](Self::write_alpha)); Matroska only.
    pub(crate) fn with_alpha(mut self) -> Self {
        self.alpha = true;
        self
    }

    pub(crate) fn add(&mut self, kind: Kind, f: &MediaFormat) -> Result<(), ExportError> {
        let n = |k: &str| f.i32(k).unwrap_or(0).max(0) as u32;
        let csd = ["csd-0", "csd-1", "csd-2"]
            .iter()
            .map_while(|k| f.buffer(k).map(<[u8]>::to_vec))
            .collect();
        self.journal.format(&TrackFormat {
            track: kind as u8,
            mime: self.mimes[kind as usize].clone(),
            csd,
            width: n("width"),
            height: n("height"),
            rate: n("sample-rate"),
            channels: n("channel-count"),
        })
    }

    fn appended(&mut self) -> Result<(), ExportError> {
        self.unsynced += 1;
        if self.unsynced >= SYNC_EVERY {
            self.unsynced = 0;
            self.journal.sync()?;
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
        let rk = match kind {
            Kind::Video => RecordKind::Video,
            Kind::Audio => RecordKind::Audio,
        };
        let f = if flags & BUFFER_FLAG_KEY_FRAME != 0 {
            if kind == Kind::Video {
                self.last_key_us = Some(pts);
            }
            FLAG_KEY_FRAME
        } else {
            0
        };
        self.journal.append(rk, f, pts, data)?;
        self.appended()
    }

    /// The alpha frame for the video frame at `pts`.
    pub(crate) fn write_alpha(&mut self, data: &[u8], pts: i64) -> Result<(), ExportError> {
        self.journal.append(RecordKind::Alpha, 0, pts, data)?;
        self.appended()
    }

    /// Muxes the journal into the container and removes it.
    pub(crate) fn finish(self) -> Result<(), ExportError> {
        self.journal.finish()?;
        let jp = journal_path(&self.out);
        crate::remux::mux_journal(
            &jp,
            self.key,
            self.container,
            &self.out,
            self.frame_us,
            self.alpha,
        )?;
        let _ = std::fs::remove_file(jp);
        Ok(())
    }
}
