//! A PNG sequence in a zip (`frame_00001.png`, …), stored without recompression.

use std::io::{Seek, Write};

use zip::write::SimpleFileOptions;
use zip::{CompressionMethod, ZipWriter};

use crate::still::write_png;
use crate::{err, EncodeError, Frame};

pub struct PngSequence<W: Write + Seek> {
    zip: ZipWriter<W>,
    next: u32,
}

impl<W: Write + Seek> PngSequence<W> {
    pub fn new(out: W) -> Self {
        PngSequence {
            zip: ZipWriter::new(out),
            next: 1,
        }
    }

    pub fn push(&mut self, f: Frame<'_>) -> Result<(), EncodeError> {
        let opts = SimpleFileOptions::default()
            .compression_method(CompressionMethod::Stored)
            .large_file(false);
        self.zip
            .start_file(format!("frame_{:05}.png", self.next), opts)
            .map_err(err("zip entry"))?;
        self.next += 1;
        let mut png = Vec::new();
        write_png(&mut png, f)?;
        self.zip.write_all(&png)?;
        Ok(())
    }

    pub fn finish(self) -> Result<W, EncodeError> {
        self.zip.finish().map_err(err("zip finish"))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn frames_are_numbered_entries() {
        let px = vec![255u8; 2 * 2 * 4];
        let mut s = PngSequence::new(std::io::Cursor::new(Vec::new()));
        for _ in 0..3 {
            s.push(Frame {
                width: 2,
                height: 2,
                rgba: &px,
            })
            .unwrap();
        }
        let bytes = s.finish().unwrap().into_inner();
        let z = zip::ZipArchive::new(std::io::Cursor::new(bytes)).unwrap();
        let names: Vec<&str> = z.file_names().collect();
        assert_eq!(names.len(), 3);
        assert!(names.contains(&"frame_00003.png"));
    }
}
