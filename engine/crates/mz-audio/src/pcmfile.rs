//! A decoded-audio cache file: a small header then interleaved little-endian i16 frames.
//! Random access by frame makes scrubbing, playback and export sample-accurate and cheap.

use std::fs::File;
use std::io::{BufWriter, Read, Seek, SeekFrom, Write};
use std::path::Path;

use crate::source::PcmSource;

const MAGIC: &[u8; 8] = b"MZPCM001";
const HEADER: u64 = 8 + 4 + 2 + 8;

/// Streams frames into a cache file; call [`finish`](Self::finish) to write the frame count.
pub struct PcmWriter {
    out: BufWriter<File>,
    frames: u64,
    channels: u16,
}

impl PcmWriter {
    pub fn create(path: &Path, rate: u32, channels: u16) -> std::io::Result<Self> {
        let mut out = BufWriter::new(File::create(path)?);
        out.write_all(MAGIC)?;
        out.write_all(&rate.to_le_bytes())?;
        out.write_all(&channels.to_le_bytes())?;
        out.write_all(&0u64.to_le_bytes())?;
        Ok(PcmWriter {
            out,
            frames: 0,
            channels,
        })
    }

    /// Appends interleaved i16 samples.
    pub fn write_i16(&mut self, samples: &[i16]) -> std::io::Result<()> {
        for s in samples {
            self.out.write_all(&s.to_le_bytes())?;
        }
        self.frames += (samples.len() / self.channels as usize) as u64;
        Ok(())
    }

    /// Appends interleaved f32 samples (-1..1), converted with rounding and clamping.
    pub fn write_f32(&mut self, samples: &[f32]) -> std::io::Result<()> {
        for s in samples {
            let v = (s.clamp(-1.0, 1.0) * 32767.0).round() as i16;
            self.out.write_all(&v.to_le_bytes())?;
        }
        self.frames += (samples.len() / self.channels as usize) as u64;
        Ok(())
    }

    pub fn finish(mut self) -> std::io::Result<u64> {
        self.out.flush()?;
        let mut f = self.out.into_inner().map_err(|e| e.into_error())?;
        f.seek(SeekFrom::Start(8 + 4 + 2))?;
        f.write_all(&self.frames.to_le_bytes())?;
        f.sync_all()?;
        Ok(self.frames)
    }
}

/// Reads a cache file with a small window buffer.
pub struct PcmFile {
    file: File,
    rate: u32,
    channels: usize,
    frames: i64,
    window_start: i64,
    window: Vec<i16>,
}

impl PcmFile {
    pub fn open(path: &Path) -> std::io::Result<Self> {
        let mut file = File::open(path)?;
        let mut head = [0u8; HEADER as usize];
        file.read_exact(&mut head)?;
        if &head[..8] != MAGIC {
            return Err(std::io::Error::new(
                std::io::ErrorKind::InvalidData,
                "not a motionZ PCM cache",
            ));
        }
        let rate = u32::from_le_bytes(head[8..12].try_into().unwrap());
        let channels = u16::from_le_bytes(head[12..14].try_into().unwrap()) as usize;
        let frames = u64::from_le_bytes(head[14..22].try_into().unwrap()) as i64;
        if channels == 0 || rate == 0 {
            return Err(std::io::Error::new(
                std::io::ErrorKind::InvalidData,
                "bad PCM header",
            ));
        }
        Ok(PcmFile {
            file,
            rate,
            channels,
            frames,
            window_start: 0,
            window: Vec::new(),
        })
    }

    fn load(&mut self, first: i64, count: usize) -> std::io::Result<()> {
        let first = first.clamp(0, self.frames);
        let count = (count as i64).min(self.frames - first).max(0) as usize;
        let mut bytes = vec![0u8; count * self.channels * 2];
        self.file.seek(SeekFrom::Start(
            HEADER + first as u64 * self.channels as u64 * 2,
        ))?;
        self.file.read_exact(&mut bytes)?;
        self.window = bytes
            .chunks_exact(2)
            .map(|b| i16::from_le_bytes([b[0], b[1]]))
            .collect();
        self.window_start = first;
        Ok(())
    }
}

impl PcmSource for PcmFile {
    fn sample_rate(&self) -> u32 {
        self.rate
    }

    fn channels(&self) -> usize {
        self.channels
    }

    fn frames(&self) -> Option<i64> {
        Some(self.frames)
    }

    fn read(&mut self, first: i64, out: &mut [f32]) -> usize {
        let ch = self.channels;
        let n = out.len() / ch;
        let (lo, hi) = (first.max(0), (first + n as i64).min(self.frames));
        out.fill(0.0);
        if lo >= hi {
            return 0;
        }
        let cached = self.window.len() as i64 / ch as i64;
        if lo < self.window_start || hi > self.window_start + cached {
            // Read a little extra so consecutive blocks hit the window.
            let want = ((hi - lo) as usize).max(16_384);
            if self.load(lo, want).is_err() {
                return 0;
            }
        }
        for f in lo..hi {
            let src = ((f - self.window_start) as usize) * ch;
            let dst = ((f - first) as usize) * ch;
            for c in 0..ch {
                out[dst + c] = self.window[src + c] as f32 / 32768.0;
            }
        }
        (hi - lo) as usize
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn write_then_random_access() {
        let dir = std::env::temp_dir().join(format!("mz-pcm-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("a.pcm");
        let mut w = PcmWriter::create(&path, 44_100, 2).unwrap();
        let samples: Vec<f32> = (0..40_000)
            .map(|i| ((i % 200) as f32 / 100.0) - 1.0)
            .collect();
        w.write_f32(&samples).unwrap();
        assert_eq!(w.finish().unwrap(), 20_000);
        let mut r = PcmFile::open(&path).unwrap();
        assert_eq!(
            (r.sample_rate(), r.channels(), r.frames()),
            (44_100, 2, Some(20_000))
        );
        let mut out = [0f32; 8];
        assert_eq!(r.read(19_998, &mut out), 2);
        assert!((out[0] - samples[39_996]).abs() < 1e-4 && out[4] == 0.0);
        assert_eq!(r.read(-2, &mut out), 2);
        assert_eq!(out[0], 0.0);
        assert!((out[4] - samples[0]).abs() < 1e-4);
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn rejects_other_files() {
        let dir = std::env::temp_dir().join(format!("mz-pcm-bad-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let p = dir.join("x.pcm");
        std::fs::write(&p, b"RIFF....WAVEfmt nothing here").unwrap();
        assert!(PcmFile::open(&p).is_err());
        std::fs::remove_dir_all(dir).unwrap();
    }
}
