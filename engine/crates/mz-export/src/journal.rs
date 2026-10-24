//! The export journal: encoded samples are appended to `<out>.mzj` as the encoders produce them,
//! and muxed into the real container only at the end. After the app is killed, an export with
//! the same key resumes from the journal's last complete video key frame instead of starting
//! over (PLAN.md P12 gate).
//!
//! Layout: `MZJ1`, the 8-byte key, then records `[kind u8][flags u32][pts i64][len u32][data]`,
//! all little-endian. Track formats are records too (JSON), so a resumed run can append the
//! formats its restarted encoders report.

use std::fs::{File, OpenOptions};
use std::io::{BufReader, BufWriter, Read, Seek, SeekFrom, Write};
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::ExportError;

const MAGIC: &[u8; 4] = b"MZJ1";
const HEADER: u64 = 12;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RecordKind {
    Video = 0,
    Audio = 1,
    /// The alpha frame of the video frame with the same pts.
    Alpha = 2,
    /// A track format (JSON [`TrackFormat`]).
    Format = 3,
}

impl RecordKind {
    fn from(b: u8) -> Option<Self> {
        Some(match b {
            0 => RecordKind::Video,
            1 => RecordKind::Audio,
            2 => RecordKind::Alpha,
            3 => RecordKind::Format,
            _ => return None,
        })
    }
}

/// A track's format as the encoder reported it.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct TrackFormat {
    /// 0 video, 1 audio.
    pub track: u8,
    pub mime: String,
    pub csd: Vec<Vec<u8>>,
    pub width: u32,
    pub height: u32,
    pub rate: u32,
    pub channels: u32,
}

/// A record's header and place; sample payloads stay on disk ([`Reader::data`]), formats are
/// read in.
#[derive(Clone, Debug, PartialEq)]
pub struct Record {
    pub kind: RecordKind,
    pub flags: u32,
    pub pts_us: i64,
    /// Byte offset of the record in the journal, and its payload length.
    pub offset: u64,
    pub len: u32,
    /// The payload of format records (empty for samples).
    pub format: Vec<u8>,
}

impl Record {
    fn payload_at(&self) -> u64 {
        self.offset + 17
    }
}

/// Reads payloads of a journal's records.
pub struct Reader {
    file: File,
}

impl Reader {
    pub fn open(path: &Path) -> Result<Self, ExportError> {
        Ok(Reader {
            file: File::open(path)?,
        })
    }

    pub fn data(&mut self, r: &Record) -> Result<Vec<u8>, ExportError> {
        let mut v = vec![0u8; r.len as usize];
        self.file.seek(SeekFrom::Start(r.payload_at()))?;
        self.file.read_exact(&mut v)?;
        Ok(v)
    }
}

pub const FLAG_KEY_FRAME: u32 = 1;

pub fn journal_path(out: &Path) -> PathBuf {
    let mut p = out.as_os_str().to_owned();
    p.push(".mzj");
    PathBuf::from(p)
}

pub struct JournalWriter {
    file: BufWriter<File>,
    /// Bytes in the journal so far, reported as the export's size (P15).
    len: u64,
}

impl JournalWriter {
    /// A new, empty journal for `key`.
    pub fn create(path: &Path, key: u64) -> Result<Self, ExportError> {
        let mut f = BufWriter::new(File::create(path)?);
        f.write_all(MAGIC)?;
        f.write_all(&key.to_le_bytes())?;
        Ok(JournalWriter {
            file: f,
            len: HEADER,
        })
    }

    /// Continues an existing journal after its first `keep` bytes (records past it are cut).
    pub fn resume(path: &Path, keep: u64) -> Result<Self, ExportError> {
        let f = OpenOptions::new().write(true).open(path)?;
        f.set_len(keep)?;
        let mut w = BufWriter::new(f);
        w.seek(SeekFrom::Start(keep))?;
        Ok(JournalWriter { file: w, len: keep })
    }

    pub fn append(
        &mut self,
        kind: RecordKind,
        flags: u32,
        pts_us: i64,
        data: &[u8],
    ) -> Result<(), ExportError> {
        let f = &mut self.file;
        f.write_all(&[kind as u8])?;
        f.write_all(&flags.to_le_bytes())?;
        f.write_all(&pts_us.to_le_bytes())?;
        f.write_all(&(data.len() as u32).to_le_bytes())?;
        f.write_all(data)?;
        self.len += 17 + data.len() as u64;
        crate::report::bytes(self.len);
        Ok(())
    }

    pub fn format(&mut self, f: &TrackFormat) -> Result<(), ExportError> {
        let json = serde_json::to_vec(f).map_err(|e| ExportError(e.to_string()))?;
        self.append(RecordKind::Format, 0, 0, &json)
    }

    /// Makes everything appended so far durable (called every few frames, so a kill loses
    /// little work).
    pub fn sync(&mut self) -> Result<(), ExportError> {
        self.file.flush()?;
        self.file.get_ref().sync_data()?;
        Ok(())
    }

    pub fn finish(mut self) -> Result<(), ExportError> {
        self.file.flush()?;
        Ok(())
    }
}

/// Reads a journal written for `key`; `None` when it is missing or belongs to another export.
/// A torn last record (the kill happened mid-write) is ignored.
pub fn read(path: &Path, key: u64) -> Result<Option<Vec<Record>>, ExportError> {
    let Ok(f) = File::open(path) else {
        return Ok(None);
    };
    let len = f.metadata()?.len();
    let mut r = BufReader::new(f);
    let mut head = [0u8; HEADER as usize];
    if r.read_exact(&mut head).is_err() || &head[..4] != MAGIC || head[4..] != key.to_le_bytes() {
        return Ok(None);
    }
    let mut out = Vec::new();
    let mut offset = HEADER;
    loop {
        let mut h = [0u8; 17];
        if offset + 17 > len || r.read_exact(&mut h).is_err() {
            break;
        }
        let n = u32::from_le_bytes(h[13..17].try_into().unwrap()) as u64;
        let Some(kind) = RecordKind::from(h[0]) else {
            break;
        };
        if offset + 17 + n > len {
            break;
        }
        let mut format = Vec::new();
        if kind == RecordKind::Format {
            format = vec![0u8; n as usize];
            r.read_exact(&mut format)?;
        } else {
            r.seek_relative(n as i64)?;
        }
        out.push(Record {
            kind,
            flags: u32::from_le_bytes(h[1..5].try_into().unwrap()),
            pts_us: i64::from_le_bytes(h[5..13].try_into().unwrap()),
            offset,
            len: n as u32,
            format,
        });
        offset += 17 + n;
    }
    Ok(Some(out))
}

/// Where a resumed export continues.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct ResumePoint {
    /// Bytes of journal to keep: everything before the last video key frame.
    pub keep: u64,
    /// The key frame's pts: video renders again from here.
    pub video_pts_us: i64,
    /// The last audio frame kept (audio runs ahead of video, so it resumes after this one).
    pub last_audio_pts_us: Option<i64>,
}

/// The last complete video key frame to resume from, or `None` when there is none.
pub fn resume_point(records: &[Record]) -> Option<ResumePoint> {
    let key = records
        .iter()
        .rev()
        .find(|r| r.kind == RecordKind::Video && r.flags & FLAG_KEY_FRAME != 0)?;
    let last_audio_pts_us = records
        .iter()
        .filter(|r| r.kind == RecordKind::Audio && r.offset < key.offset)
        .map(|r| r.pts_us)
        .max();
    Some(ResumePoint {
        keep: key.offset,
        video_pts_us: key.pts_us,
        last_audio_pts_us,
    })
}

/// The latest format reported for each track.
pub fn formats(records: &[Record]) -> Vec<TrackFormat> {
    let mut f: Vec<TrackFormat> = Vec::new();
    for r in records.iter().filter(|r| r.kind == RecordKind::Format) {
        if let Ok(t) = serde_json::from_slice::<TrackFormat>(&r.format) {
            f.retain(|x| x.track != t.track);
            f.push(t);
        }
    }
    f.sort_by_key(|t| t.track);
    f
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tmp(name: &str) -> PathBuf {
        let d = std::env::temp_dir().join("mz-journal-tests");
        std::fs::create_dir_all(&d).unwrap();
        d.join(name)
    }

    #[test]
    fn round_trip_resume_point_and_torn_tail() {
        let p = tmp("a.mzj");
        let mut w = JournalWriter::create(&p, 42).unwrap();
        let fmt = TrackFormat {
            track: 0,
            mime: "video/avc".into(),
            csd: vec![vec![1, 2]],
            width: 64,
            height: 48,
            rate: 0,
            channels: 0,
        };
        w.format(&fmt).unwrap();
        // GOPs of 3 at 10 fps with audio interleaved.
        for i in 0..8i64 {
            let key = if i % 3 == 0 { FLAG_KEY_FRAME } else { 0 };
            w.append(RecordKind::Video, key, i * 100_000, &[i as u8; 10])
                .unwrap();
            w.append(RecordKind::Audio, 0, i * 100_000 + 50_000, &[9; 4])
                .unwrap();
        }
        w.finish().unwrap();
        // A kill mid-record leaves a torn tail.
        let mut f = OpenOptions::new().append(true).open(&p).unwrap();
        f.write_all(&[0, 1, 0, 0, 0, 0xFF]).unwrap();
        drop(f);

        assert!(read(&p, 7).unwrap().is_none(), "another export's journal");
        let recs = read(&p, 42).unwrap().unwrap();
        assert_eq!(recs.len(), 17);
        assert_eq!(formats(&recs), vec![fmt]);
        let rp = resume_point(&recs).unwrap();
        assert_eq!(rp.video_pts_us, 600_000, "the last key frame (frame 6)");
        assert_eq!(rp.last_audio_pts_us, Some(550_000));
        // Resuming cuts frame 6 onwards, including audio after it.
        let mut w = JournalWriter::resume(&p, rp.keep).unwrap();
        w.append(RecordKind::Video, FLAG_KEY_FRAME, 600_000, &[60; 10])
            .unwrap();
        w.finish().unwrap();
        let recs = read(&p, 42).unwrap().unwrap();
        let videos: Vec<i64> = recs
            .iter()
            .filter(|r| r.kind == RecordKind::Video)
            .map(|r| r.pts_us)
            .collect();
        assert_eq!(
            videos,
            [0, 100_000, 200_000, 300_000, 400_000, 500_000, 600_000]
        );
        let mut rd = Reader::open(&p).unwrap();
        assert_eq!(rd.data(recs.last().unwrap()).unwrap(), vec![60; 10]);
        assert!(recs
            .iter()
            .all(|r| r.kind != RecordKind::Audio || r.pts_us < 600_000));
    }
}
