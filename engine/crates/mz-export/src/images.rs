//! Image exports (ADR-0017): GIF, animated WebP, zipped PNG sequences and stills. Frames are
//! rendered offscreen through any GL context and read back, so the same code runs on the host
//! (Mesa) and on Android.

use std::fs::File;
use std::io::BufWriter;
use std::path::Path;
use std::time::Instant;

use mz_encode::gif::{global_palette, GifOptions, GifWriter, PaletteMode};
use mz_encode::sequence::PngSequence;
use mz_encode::still::{write_jpeg, write_png};
use mz_encode::webp::WebpWriter;
use mz_encode::Frame;
use mz_gpu::{Format, RenderTarget};
use mz_model::{Color, Document};
use mz_render::{ImageProvider, RenderRequest, Renderer};

use crate::format::{ExportFormat, StillFormat};
use crate::plan::ExportSettings;
use crate::report::Stage;
use crate::{err, ExportError};

#[derive(Clone, Debug, PartialEq)]
pub struct ImageReport {
    /// Frames rendered (GIF may write fewer: frames under 2 cs are merged).
    pub frames: u32,
    pub elapsed_ms: u64,
    pub bytes: u64,
}

/// The document to render: without its background when the export is transparent.
pub fn prepared(doc: &Document, s: &ExportSettings) -> Option<Document> {
    (s.transparent && s.format.supports_alpha()).then(|| {
        let mut d = doc.clone();
        d.root.background = Color::TRANSPARENT;
        d
    })
}

/// Straight alpha from the renderer's premultiplied output, in place.
pub fn unpremultiply(px: &mut [u8]) {
    for p in px.chunks_exact_mut(4) {
        let a = p[3] as u32;
        if a > 0 && a < 255 {
            for c in &mut p[..3] {
                *c = ((*c as u32 * 255 + a / 2) / a).min(255) as u8;
            }
        }
    }
}

struct Grabber {
    target: RenderTarget,
    size: (u32, u32),
    scripts: std::cell::RefCell<Option<mz_script::resolve::FrameResolver>>,
}

impl Grabber {
    fn frame(
        &self,
        r: &mut Renderer,
        doc: &Document,
        time: f64,
        images: &mut dyn ImageProvider,
    ) -> Result<Vec<u8>, ExportError> {
        let doc = crate::scripts::frame(&mut self.scripts.borrow_mut(), doc, time);
        let req = RenderRequest {
            document: &doc,
            scene: &doc.root,
            time,
            output: self.size,
        };
        r.render(&req, Some(&self.target), images)
            .map_err(err("render"))?;
        let mut px = r.gpu.read_rgba8(&self.target).map_err(err("read back"))?;
        unpremultiply(&mut px);
        Ok(px)
    }
}

/// Renders `doc` over `s` into an image format at `out`. `progress(done, total)` after each
/// frame; returning false cancels.
pub fn export_images(
    doc: &Document,
    s: &ExportSettings,
    out: &Path,
    r: &mut Renderer,
    images: &mut dyn ImageProvider,
    mut progress: impl FnMut(u32, u32) -> bool,
) -> Result<ImageReport, ExportError> {
    s.format.validate().map_err(ExportError)?;
    let started = Instant::now();
    let owned = prepared(doc, s);
    let doc = owned.as_ref().unwrap_or(doc);
    let (w, h) = (s.width.max(1), s.height.max(1));
    let target = r
        .gpu
        .create_target(w, h, Format::Rgba8)
        .map_err(err("target"))?;
    let g = Grabber {
        target,
        size: (w, h),
        scripts: std::cell::RefCell::new(crate::scripts::resolver()),
    };
    let part = crate::report::part_path(out);
    let result = run(doc, s, &part, r, images, &g, &mut progress);
    r.gpu.delete_target(g.target);
    let frames = crate::report::finish_part(
        &part,
        out,
        result.and_then(|f| {
            verify_image(&part, s)?;
            Ok(f)
        }),
    )?;
    Ok(ImageReport {
        frames,
        elapsed_ms: started.elapsed().as_millis() as u64,
        bytes: std::fs::metadata(out).map(|m| m.len()).unwrap_or(0),
    })
}

/// Checks that an image export starts as its format does.
fn verify_image(path: &Path, s: &ExportSettings) -> Result<(), ExportError> {
    let (offset, magic): (usize, &[u8]) = match s.format {
        ExportFormat::Gif { .. } => (0, b"GIF8"),
        ExportFormat::Webp { .. } => (8, b"WEBP"),
        ExportFormat::PngSequence => (0, b"PK\x03\x04"),
        ExportFormat::Still {
            format: StillFormat::Png,
            ..
        } => (1, b"PNG"),
        ExportFormat::Still { .. } => (0, b"\xff\xd8\xff"),
        ExportFormat::Video { .. } | ExportFormat::Audio(_) => (0, b""),
    };
    crate::report::verify(path, offset, magic)
}

fn run(
    doc: &Document,
    s: &ExportSettings,
    out: &Path,
    r: &mut Renderer,
    images: &mut dyn ImageProvider,
    g: &Grabber,
    progress: &mut dyn FnMut(u32, u32) -> bool,
) -> Result<u32, ExportError> {
    let (w, h) = g.size;
    let file = BufWriter::new(crate::report::Counted::new(File::create(out)?));
    let fps = s.frame_rate.as_f64();
    let total = s.frame_count() as u32;
    let mut done = 0u32;
    let mut each = |r: &mut Renderer,
                    images: &mut dyn ImageProvider,
                    f: &mut dyn FnMut(&[u8]) -> Result<(), ExportError>|
     -> Result<(), ExportError> {
        crate::report::stage(Stage::Render);
        for job in s.frames() {
            let px = g.frame(r, doc, job.time, images)?;
            f(&px)?;
            done += 1;
            if let Some(max_h) = crate::report::preview_due() {
                let (pw, ph, small) = crate::report::shrink(&px, w, h, max_h);
                crate::report::preview(done, pw, ph, small);
            }
            if !progress(done, total) {
                return Err(ExportError("cancelled".into()));
            }
        }
        Ok(())
    };
    fn frame_of(w: u32, h: u32, px: &[u8]) -> Frame<'_> {
        Frame {
            width: w,
            height: h,
            rgba: px,
        }
    }
    match s.format {
        ExportFormat::Gif {
            global_palette: global,
            dither,
            repeat,
        } => {
            let palette = if global {
                // Sample up to eight frames spread over the range.
                let jobs: Vec<_> = s.frames().collect();
                let step = (jobs.len() / 8).max(1);
                let mut samples = Vec::new();
                for j in jobs.iter().step_by(step).take(8) {
                    samples.push(g.frame(r, doc, j.time, images)?);
                }
                let frames: Vec<Frame<'_>> = samples.iter().map(|p| frame_of(w, h, p)).collect();
                Some(global_palette(&frames))
            } else {
                None
            };
            let opts = GifOptions {
                fps,
                palette: if global {
                    PaletteMode::Global
                } else {
                    PaletteMode::PerFrame
                },
                dither,
                repeat,
            };
            let mut gif = GifWriter::new(file, w, h, opts, palette)?;
            each(r, images, &mut |px| Ok(gif.push(frame_of(w, h, px))?))?;
            crate::report::stage(Stage::Package);
            gif.finish()?;
        }
        ExportFormat::Webp { loops } => {
            let alpha = s.transparent;
            let mut webp = WebpWriter::new(file, w, h, fps, loops, alpha)?;
            each(r, images, &mut |px| Ok(webp.push(frame_of(w, h, px))?))?;
            crate::report::stage(Stage::Package);
            webp.finish()?;
        }
        ExportFormat::PngSequence => {
            let mut seq = PngSequence::new(file);
            each(r, images, &mut |px| Ok(seq.push(frame_of(w, h, px))?))?;
            crate::report::stage(Stage::Package);
            seq.finish()?;
        }
        ExportFormat::Still { format, at_ms } => {
            let px = g.frame(r, doc, at_ms as f64, images)?;
            // The Done screen shows the last preview: a still sends its one frame too.
            if let Some(max_h) = crate::report::preview_due() {
                let (pw, ph, small) = crate::report::shrink(&px, w, h, max_h);
                crate::report::preview(1, pw, ph, small);
            }
            match format {
                StillFormat::Png => write_png(file, frame_of(w, h, &px))?,
                StillFormat::Jpeg { quality } => {
                    let b = doc.root.background;
                    let bg = [b.r, b.g, b.b].map(|c| (c.clamp(0.0, 1.0) * 255.0).round() as u8);
                    write_jpeg(file, frame_of(w, h, &px), quality, bg)?
                }
            }
            done = 1;
            progress(1, 1);
        }
        ExportFormat::Video { .. } | ExportFormat::Audio(_) => {
            return Err(ExportError("not an image format".into()))
        }
    }
    Ok(done)
}
