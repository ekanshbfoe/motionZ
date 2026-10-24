//! 16-bit PCM WAV with a header patched at the end (or a known length up front).

use std::io::{Seek, SeekFrom, Write};

use crate::EncodeError;

pub struct WavWriter<W: Write + Seek> {
    out: W,
    channels: u16,
    data_bytes: u64,
}

impl<W: Write + Seek> WavWriter<W> {
    pub fn new(mut out: W, rate: u32, channels: u16) -> Result<Self, EncodeError> {
        let block = channels as u32 * 2;
        out.write_all(b"RIFF\0\0\0\0WAVEfmt ")?;
        out.write_all(&16u32.to_le_bytes())?;
        out.write_all(&1u16.to_le_bytes())?;
        out.write_all(&channels.to_le_bytes())?;
        out.write_all(&rate.to_le_bytes())?;
        out.write_all(&(rate * block).to_le_bytes())?;
        out.write_all(&(block as u16).to_le_bytes())?;
        out.write_all(&16u16.to_le_bytes())?;
        out.write_all(b"data\0\0\0\0")?;
        Ok(WavWriter {
            out,
            channels,
            data_bytes: 0,
        })
    }

    /// Interleaved float samples in -1..1 (clipped), converted to 16 bits.
    pub fn write(&mut self, samples: &[f32]) -> Result<(), EncodeError> {
        debug_assert!(samples.len() % self.channels as usize == 0);
        let mut buf = Vec::with_capacity(samples.len() * 2);
        for s in samples {
            let v = (s.clamp(-1.0, 1.0) * 32767.0).round() as i16;
            buf.extend_from_slice(&v.to_le_bytes());
        }
        self.out.write_all(&buf)?;
        self.data_bytes += buf.len() as u64;
        Ok(())
    }

    pub fn finish(mut self) -> Result<W, EncodeError> {
        if self.data_bytes > u32::MAX as u64 - 36 {
            return Err(EncodeError("WAV files are limited to 4 GB".into()));
        }
        let d = self.data_bytes as u32;
        self.out.seek(SeekFrom::Start(4))?;
        self.out.write_all(&(36 + d).to_le_bytes())?;
        self.out.seek(SeekFrom::Start(40))?;
        self.out.write_all(&d.to_le_bytes())?;
        self.out.seek(SeekFrom::End(0))?;
        Ok(self.out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn header_sizes_match_the_data() {
        let mut w = WavWriter::new(std::io::Cursor::new(Vec::new()), 48000, 2).unwrap();
        w.write(&[0.0, 1.0, -1.0, 0.5]).unwrap();
        let b = w.finish().unwrap().into_inner();
        assert_eq!(b.len(), 44 + 8);
        assert_eq!(u32::from_le_bytes(b[4..8].try_into().unwrap()), 44);
        assert_eq!(u32::from_le_bytes(b[40..44].try_into().unwrap()), 8);
        assert_eq!(i16::from_le_bytes([b[46], b[47]]), 32767);
        assert_eq!(i16::from_le_bytes([b[48], b[49]]), -32767);
    }
}
