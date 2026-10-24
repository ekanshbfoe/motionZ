//! Animated WebP: lossless frames (VP8L from `image-webp`) in a hand-written extended RIFF
//! container (VP8X + ANIM + ANMF), with millisecond durations that keep the exact running time.

use std::io::Write;

use crate::{err, frame_end, EncodeError, Frame};

pub struct WebpWriter<W: Write> {
    out: W,
    width: u32,
    height: u32,
    fps: f64,
    /// `0` loops forever.
    loops: u16,
    frames: Vec<Vec<u8>>,
    durations: Vec<u32>,
    alpha: bool,
    pushed: u64,
    written_ms: u64,
}

fn chunk(tag: &[u8; 4], body: &[u8]) -> Vec<u8> {
    let mut v = Vec::with_capacity(body.len() + 9);
    v.extend_from_slice(tag);
    v.extend_from_slice(&(body.len() as u32).to_le_bytes());
    v.extend_from_slice(body);
    if body.len() % 2 == 1 {
        v.push(0);
    }
    v
}

fn u24(v: u32) -> [u8; 3] {
    let b = v.to_le_bytes();
    [b[0], b[1], b[2]]
}

/// The VP8L chunk (header and payload) inside a simple-format WebP file.
fn vp8l_chunk(file: &[u8]) -> Result<Vec<u8>, EncodeError> {
    let mut i = 12;
    while i + 8 <= file.len() {
        let tag = &file[i..i + 4];
        let len = u32::from_le_bytes(file[i + 4..i + 8].try_into().unwrap()) as usize;
        let end = (i + 8 + len + (len & 1)).min(file.len());
        if tag == b"VP8L" {
            return Ok(file[i..end].to_vec());
        }
        i = end;
    }
    Err(EncodeError("encoder produced no VP8L chunk".into()))
}

impl<W: Write> WebpWriter<W> {
    /// Frames are buffered compressed and written on [`finish`](Self::finish) (the header needs
    /// the alpha flag of every frame).
    pub fn new(out: W, width: u32, height: u32, fps: f64, loops: u16) -> Result<Self, EncodeError> {
        if width == 0 || height == 0 || width > 1 << 14 || height > 1 << 14 {
            return Err(EncodeError("WebP frames are 1..16384 px".into()));
        }
        Ok(WebpWriter {
            out,
            width,
            height,
            fps,
            loops,
            frames: Vec::new(),
            durations: Vec::new(),
            alpha: false,
            pushed: 0,
            written_ms: 0,
        })
    }

    pub fn push(&mut self, f: Frame<'_>) -> Result<(), EncodeError> {
        let end = frame_end(self.pushed, 1000.0 / self.fps);
        self.pushed += 1;
        let mut file = Vec::new();
        image_webp::WebPEncoder::new(&mut file)
            .encode(f.rgba, f.width, f.height, image_webp::ColorType::Rgba8)
            .map_err(err("webp frame"))?;
        self.alpha |= f.rgba.chunks_exact(4).any(|p| p[3] != 255);
        self.frames.push(vp8l_chunk(&file)?);
        self.durations.push((end - self.written_ms) as u32);
        self.written_ms = end;
        Ok(())
    }

    pub fn finish(mut self) -> Result<W, EncodeError> {
        let mut body = Vec::new();
        let flags: u8 = 0x02 | if self.alpha { 0x10 } else { 0 };
        let mut vp8x = vec![flags, 0, 0, 0];
        vp8x.extend_from_slice(&u24(self.width - 1));
        vp8x.extend_from_slice(&u24(self.height - 1));
        body.extend(chunk(b"VP8X", &vp8x));
        let mut anim = 0u32.to_le_bytes().to_vec();
        anim.extend_from_slice(&self.loops.to_le_bytes());
        body.extend(chunk(b"ANIM", &anim));
        for (data, ms) in self.frames.iter().zip(&self.durations) {
            let mut f = Vec::with_capacity(data.len() + 16);
            f.extend_from_slice(&u24(0));
            f.extend_from_slice(&u24(0));
            f.extend_from_slice(&u24(self.width - 1));
            f.extend_from_slice(&u24(self.height - 1));
            f.extend_from_slice(&u24((*ms).min(0xFF_FFFF)));
            // Full frames: no blending (bit 1), no disposal.
            f.push(0b10);
            f.extend_from_slice(data);
            body.extend(chunk(b"ANMF", &f));
        }
        self.out.write_all(b"RIFF")?;
        self.out.write_all(&(body.len() as u32 + 4).to_le_bytes())?;
        self.out.write_all(b"WEBP")?;
        self.out.write_all(&body)?;
        Ok(self.out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn decodes_as_an_animation_with_exact_timing() {
        let mut w = WebpWriter::new(Vec::new(), 8, 4, 30.0, 0).unwrap();
        for i in 0..30u8 {
            let px: Vec<u8> = (0..32).flat_map(|_| [i * 8, 100, 200, 255]).collect();
            w.push(Frame {
                width: 8,
                height: 4,
                rgba: &px,
            })
            .unwrap();
        }
        let bytes = w.finish().unwrap();
        let mut d = image_webp::WebPDecoder::new(std::io::Cursor::new(bytes)).unwrap();
        assert!(d.is_animated());
        assert_eq!(d.num_frames(), 30);
        // Opaque animations decode to RGB.
        assert!(!d.has_alpha());
        let mut buf = vec![0; d.output_buffer_size().unwrap()];
        let mut total = 0;
        for i in 0..30u8 {
            total += d.read_frame(&mut buf).unwrap();
            assert_eq!(&buf[..3], &[i * 8, 100, 200]);
        }
        assert_eq!(total, 1000);
    }
}
