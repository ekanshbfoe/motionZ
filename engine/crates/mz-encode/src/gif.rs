//! Animated GIF (spec: blueprint 26 §5.2 quirks fixed): global or per-frame median-cut palettes,
//! optional dithering, delays that keep the exact running time, a minimum 2 cs delay (players
//! slow shorter ones down to 10 cs, so faster frames are dropped instead), loop count, and
//! unchanged regions cropped away between opaque frames.

use std::borrow::Cow;
use std::io::Write;

use gif::{DisposalMethod, Encoder, Repeat};

use crate::palette::{Histogram, Palette};
use crate::{err, frame_end, EncodeError, Frame};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PaletteMode {
    /// One palette for the whole animation (build it with [`global_palette`]).
    Global,
    /// A palette per frame (better colour, larger file).
    PerFrame,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct GifOptions {
    pub fps: f64,
    pub palette: PaletteMode,
    pub dither: bool,
    /// `None` loops forever; `Some(n)` plays n + 1 times.
    pub repeat: Option<u16>,
}

/// A palette for [`PaletteMode::Global`] from sample frames (a transparent slot is kept free).
pub fn global_palette(samples: &[Frame<'_>]) -> Palette {
    let mut h = Histogram::default();
    for f in samples {
        h.add_rgba(f.rgba);
    }
    h.palette(255)
}

pub struct GifWriter<W: Write> {
    enc: Encoder<W>,
    opts: GifOptions,
    width: u32,
    height: u32,
    global: Option<Palette>,
    /// Frames pushed, and the running time (cs) written so far.
    pushed: u64,
    written_cs: u64,
    /// The last written frame (to crop unchanged areas) and whether it had transparency.
    prev: Option<(Vec<u8>, bool)>,
    pending: Option<PendingFrame>,
    pub frames_written: u64,
}

struct PendingFrame {
    frame: gif::Frame<'static>,
}

const TRANSPARENT: u8 = 255;

fn rgb_bytes(p: &Palette) -> Vec<u8> {
    let mut v: Vec<u8> = p.colors.iter().flatten().copied().collect();
    // Pad to 256 entries so the transparent slot exists.
    v.resize(256 * 3, 0);
    v
}

impl<W: Write> GifWriter<W> {
    pub fn new(
        out: W,
        width: u32,
        height: u32,
        opts: GifOptions,
        global: Option<Palette>,
    ) -> Result<Self, EncodeError> {
        if width > u16::MAX as u32 || height > u16::MAX as u32 {
            return Err(EncodeError("GIF frames are at most 65535 px".into()));
        }
        let gp = match (&global, opts.palette) {
            (Some(p), PaletteMode::Global) => rgb_bytes(p),
            (None, PaletteMode::Global) => {
                return Err(EncodeError("a global palette is required".into()))
            }
            _ => Vec::new(),
        };
        let mut enc = Encoder::new(out, width as u16, height as u16, &gp).map_err(err("gif"))?;
        enc.set_repeat(match opts.repeat {
            None => Repeat::Infinite,
            Some(n) => Repeat::Finite(n),
        })
        .map_err(err("gif repeat"))?;
        Ok(GifWriter {
            enc,
            opts,
            width,
            height,
            global,
            pushed: 0,
            written_cs: 0,
            prev: None,
            pending: None,
            frames_written: 0,
        })
    }

    /// Adds the next frame of the animation (frames are evenly spaced at `fps`).
    pub fn push(&mut self, f: Frame<'_>) -> Result<(), EncodeError> {
        if (f.width, f.height) != (self.width, self.height) {
            return Err(EncodeError("frame size changed".into()));
        }
        let index = self.pushed;
        self.pushed += 1;
        let end_cs = frame_end(index, 100.0 / self.opts.fps);
        // A frame shown for under 2 cs is dropped; the previous one stays up longer.
        let shown_from =
            self.written_cs + self.pending.as_ref().map_or(0, |p| p.frame.delay as u64);
        if end_cs < shown_from + 2 && self.pending.is_some() {
            if let Some(p) = &mut self.pending {
                p.frame.delay = (end_cs - self.written_cs) as u16;
            }
            return Ok(());
        }
        self.flush_pending()?;
        let has_alpha = f.rgba.chunks_exact(4).any(|p| p[3] < 128);
        let w = self.width as usize;
        // Crop to what changed since the previous frame when both are fully opaque.
        let (x0, y0, x1, y1) = match &self.prev {
            Some((prev, false)) if !has_alpha => {
                changed_rect(prev, f.rgba, w).unwrap_or((0, 0, 1, 1))
            }
            _ => (0, 0, w, self.height as usize),
        };
        let mut crop = Vec::with_capacity((x1 - x0) * (y1 - y0) * 4);
        for y in y0..y1 {
            crop.extend_from_slice(&f.rgba[(y * w + x0) * 4..(y * w + x1) * 4]);
        }
        let transparent = has_alpha.then_some(TRANSPARENT);
        let (indices, local) = match (&mut self.global, self.opts.palette) {
            (Some(p), PaletteMode::Global) => {
                (p.index(x1 - x0, &crop, self.opts.dither, transparent), None)
            }
            _ => {
                let mut h = Histogram::default();
                h.add_rgba(&crop);
                let mut p = h.palette(255);
                let idx = p.index(x1 - x0, &crop, self.opts.dither, transparent);
                (idx, Some(rgb_bytes(&p)))
            }
        };
        let frame = gif::Frame {
            width: (x1 - x0) as u16,
            height: (y1 - y0) as u16,
            left: x0 as u16,
            top: y0 as u16,
            delay: (end_cs - self.written_cs) as u16,
            // Transparent frames must clear what was there; opaque ones paint over it.
            dispose: if has_alpha {
                DisposalMethod::Background
            } else {
                DisposalMethod::Keep
            },
            transparent,
            palette: local,
            buffer: Cow::Owned(indices),
            ..Default::default()
        };
        self.prev = Some((f.rgba.to_vec(), has_alpha));
        self.pending = Some(PendingFrame { frame });
        Ok(())
    }

    fn flush_pending(&mut self) -> Result<(), EncodeError> {
        if let Some(p) = self.pending.take() {
            self.written_cs += p.frame.delay as u64;
            self.enc.write_frame(&p.frame).map_err(err("gif frame"))?;
            self.frames_written += 1;
        }
        Ok(())
    }

    /// Writes the last frame and the trailer.
    pub fn finish(mut self) -> Result<W, EncodeError> {
        self.flush_pending()?;
        self.enc.into_inner().map_err(err("gif finish"))
    }
}

/// The bounding box `(x0, y0, x1, y1)` of pixels that differ, or `None` when none do.
fn changed_rect(a: &[u8], b: &[u8], width: usize) -> Option<(usize, usize, usize, usize)> {
    let (mut x0, mut y0, mut x1, mut y1) = (usize::MAX, usize::MAX, 0, 0);
    for (i, (pa, pb)) in a.chunks_exact(4).zip(b.chunks_exact(4)).enumerate() {
        if pa != pb {
            let (x, y) = (i % width, i / width);
            x0 = x0.min(x);
            y0 = y0.min(y);
            x1 = x1.max(x + 1);
            y1 = y1.max(y + 1);
        }
    }
    (x0 != usize::MAX).then_some((x0, y0, x1, y1))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn frames(n: usize, w: u32, h: u32) -> Vec<Vec<u8>> {
        (0..n)
            .map(|i| {
                let mut px = vec![0u8; (w * h * 4) as usize];
                for y in 0..h {
                    for x in 0..w {
                        let k = ((y * w + x) * 4) as usize;
                        let on = (x as usize / 4 + i) % 2 == 0;
                        px[k..k + 4].copy_from_slice(if on {
                            &[255, 120, 0, 255]
                        } else {
                            &[0, 60, 200, 255]
                        });
                    }
                }
                // A moving white dot.
                let k = ((h / 2 * w + i as u32 % w) * 4) as usize;
                px[k..k + 4].copy_from_slice(&[255, 255, 255, 255]);
                px
            })
            .collect()
    }

    fn decode(bytes: &[u8]) -> (Vec<u16>, u16, Vec<Vec<u8>>) {
        let mut o = gif::DecodeOptions::new();
        o.set_color_output(gif::ColorOutput::RGBA);
        let mut d = o.read_info(bytes).unwrap();
        let mut delays = Vec::new();
        let mut out = Vec::new();
        let w = d.width();
        while let Some(f) = d.read_next_frame().unwrap() {
            delays.push(f.delay);
            out.push(f.buffer.to_vec());
        }
        (delays, w, out)
    }

    #[test]
    fn delays_keep_exact_running_time_and_drop_too_fast_frames() {
        // 30 fps: 3.33 cs per frame → delays 3,4,3,3,4,3… summing to exactly 1 s per 30 frames.
        let fr = frames(30, 16, 8);
        let mut g = GifWriter::new(
            Vec::new(),
            16,
            8,
            GifOptions {
                fps: 30.0,
                palette: PaletteMode::PerFrame,
                dither: false,
                repeat: None,
            },
            None,
        )
        .unwrap();
        for f in &fr {
            g.push(Frame {
                width: 16,
                height: 8,
                rgba: f,
            })
            .unwrap();
        }
        let (delays, _, _) = decode(&g.finish().unwrap());
        assert_eq!(delays.len(), 30);
        assert_eq!(delays.iter().map(|&d| d as u32).sum::<u32>(), 100);
        // 60 fps would need 1.67 cs frames: every other frame is dropped, time still exact.
        let fr = frames(60, 16, 8);
        let mut g = GifWriter::new(
            Vec::new(),
            16,
            8,
            GifOptions {
                fps: 60.0,
                palette: PaletteMode::PerFrame,
                dither: false,
                repeat: Some(2),
            },
            None,
        )
        .unwrap();
        for f in &fr {
            g.push(Frame {
                width: 16,
                height: 8,
                rgba: f,
            })
            .unwrap();
        }
        let (delays, _, _) = decode(&g.finish().unwrap());
        assert!(delays.iter().all(|&d| d >= 2), "{delays:?}");
        assert_eq!(delays.iter().map(|&d| d as u32).sum::<u32>(), 100);
        // At most 50 frames fit a second at the 2 cs minimum.
        assert!(delays.len() <= 50 && delays.len() > 30, "{}", delays.len());
    }

    #[test]
    fn global_palette_round_trips_colours_and_crops_unchanged_areas() {
        let fr = frames(4, 16, 8);
        let samples: Vec<Frame<'_>> = fr
            .iter()
            .map(|f| Frame {
                width: 16,
                height: 8,
                rgba: f,
            })
            .collect();
        let mut g = GifWriter::new(
            Vec::new(),
            16,
            8,
            GifOptions {
                fps: 10.0,
                palette: PaletteMode::Global,
                dither: false,
                repeat: None,
            },
            Some(global_palette(&samples)),
        )
        .unwrap();
        for f in &samples {
            g.push(*f).unwrap();
        }
        let bytes = g.finish().unwrap();
        let (_, w, decoded) = decode(&bytes);
        assert_eq!(w, 16);
        // The decoder composes frames: the last one matches the input exactly (3 colours).
        assert_eq!(decoded.last().unwrap(), fr.last().unwrap());
    }

    #[test]
    fn transparency_survives() {
        let mut px = vec![0u8; 8 * 8 * 4];
        for (i, p) in px.chunks_exact_mut(4).enumerate() {
            if i % 2 == 0 {
                p.copy_from_slice(&[200, 30, 30, 255]);
            }
        }
        let mut g = GifWriter::new(
            Vec::new(),
            8,
            8,
            GifOptions {
                fps: 10.0,
                palette: PaletteMode::PerFrame,
                dither: true,
                repeat: None,
            },
            None,
        )
        .unwrap();
        g.push(Frame {
            width: 8,
            height: 8,
            rgba: &px,
        })
        .unwrap();
        let (_, _, decoded) = decode(&g.finish().unwrap());
        let f = &decoded[0];
        assert_eq!(&f[0..4], &[200, 30, 30, 255]);
        assert_eq!(f[7], 0, "odd pixels stay transparent");
    }
}
