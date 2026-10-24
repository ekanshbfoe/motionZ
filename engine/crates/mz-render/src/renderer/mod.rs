use std::collections::HashMap;

use mz_gpu::{
    BlendState, Format, Gpu, GpuError, GradientPaint, GradientShape, MeshPaint, MsaaTarget,
    RenderTarget, Texture,
};
use mz_model::content::{BrushTool, Content, DrawingContent, TextContent};
use mz_model::paint::{BlendMode, Border, Fill, Fit, Gradient, GradientKind, Stroke, StrokeAlign};
use mz_model::{Affine2, Color, Document, Element, EvalCtx, Id, MediaKind, Scene, Vec2};
use mz_vector::{strokeops, Mesh};

/// Points as used by text geometry.
mod lyon_point {
    pub use mz_vector::lyon_math::{point, Point};
}

use crate::layout::world_matrices;

#[derive(Debug)]
pub enum RenderError {
    Gpu(GpuError),
}

impl std::fmt::Display for RenderError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            RenderError::Gpu(e) => e.fmt(f),
        }
    }
}

impl std::error::Error for RenderError {}

impl From<GpuError> for RenderError {
    fn from(e: GpuError) -> Self {
        RenderError::Gpu(e)
    }
}

/// Supplies decoded still images and video frames by media id.
pub trait ImageProvider {
    /// Top-down straight-alpha RGBA8 pixels and size, or `None` when unavailable.
    fn image(&mut self, media: Id) -> Option<(u32, u32, Vec<u8>)>;

    /// A GPU texture holding the video frame shown at `media_time_ms`. The texture stays valid
    /// until the next call for the same media.
    fn video_frame(&mut self, _gpu: &mut Gpu, _media: Id, _media_time_ms: f64) -> Option<Texture> {
        None
    }

    /// A colour lookup table for the LUT effect, or `None` when unavailable.
    fn lut(&mut self, _media: Id) -> Option<mz_effects::cube::Lut> {
        None
    }
}

/// Provides nothing (missing media renders as nothing).
pub struct NoImages;

impl ImageProvider for NoImages {
    fn image(&mut self, _media: Id) -> Option<(u32, u32, Vec<u8>)> {
        None
    }
}

/// What to draw and where.
pub struct RenderRequest<'a> {
    pub document: &'a Document,
    pub scene: &'a Scene,
    /// Timeline time in ms (fractional for motion blur and retimed nests).
    pub time: f64,
    /// Output size in pixels; the scene is scaled uniformly to fit (letterboxed).
    pub output: (u32, u32),
}

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct FrameStats {
    pub layers_drawn: u32,
    pub textures_uploaded: u32,
}

pub struct Renderer {
    pub gpu: Gpu,
    images: HashMap<Id, Texture>,
    /// Uploaded LUT strips and their sizes, by media id.
    luts: HashMap<Id, (Texture, u32)>,
    /// Tessellated drawing strokes per element, keyed by a hash of the strokes and tolerance.
    drawings: HashMap<Id, (u64, Vec<Mesh>)>,
    /// Multisampling for the composite (0 = off). Export keeps the default; preview follows the device policy.
    msaa_samples: u32,
    msaa: Option<MsaaTarget>,
    /// Fonts available to text layers (the bundled font plus any the app registers).
    pub fonts: mz_text::FontStore,
    /// Effect detail, 0..1: 1 in export; the preview follows the device policy. Effects may only
    /// spend fewer samples with it, never change their look.
    pub effect_lod: f32,
}

mod content;
mod effects;
mod layers;

use content::*;
use effects::*;
use layers::*;

impl Renderer {
    pub fn new(gpu: Gpu) -> Self {
        Renderer {
            gpu,
            images: HashMap::new(),
            drawings: HashMap::new(),
            luts: HashMap::new(),
            msaa_samples: 4,
            msaa: None,
            fonts: mz_text::FontStore::with_bundled(),
            effect_lod: 1.0,
        }
    }

    pub fn set_msaa(&mut self, samples: u32) {
        if samples != self.msaa_samples {
            self.msaa_samples = samples;
            if let Some(m) = self.msaa.take() {
                self.gpu.delete_msaa_target(m);
            }
        }
    }

    /// Binds the multisampled composite target for `size` when enabled and supported.
    fn bind_msaa(&mut self, size: (u32, u32)) -> bool {
        if self.msaa_samples < 2 || self.gpu.caps().max_samples < 2 {
            return false;
        }
        if self
            .msaa
            .as_ref()
            .is_none_or(|m| (m.width, m.height) != size)
        {
            if let Some(m) = self.msaa.take() {
                self.gpu.delete_msaa_target(m);
            }
            match self
                .gpu
                .create_msaa_target(size.0, size.1, self.msaa_samples, Format::Rgba8)
            {
                Ok(m) => self.msaa = Some(m),
                Err(_) => {
                    // Unsupported: fall back to drawing without multisampling from now on.
                    self.msaa_samples = 0;
                    return false;
                }
            }
        }
        let m = self.msaa.as_ref().unwrap();
        self.gpu.bind_msaa(m);
        true
    }

    /// Renders into `target`, or into the bound window when `target` is `None`.
    pub fn render(
        &mut self,
        req: &RenderRequest<'_>,
        target: Option<&RenderTarget>,
        images: &mut dyn ImageProvider,
    ) -> Result<FrameStats, RenderError> {
        let mut stats = FrameStats::default();
        let scene = req.scene;
        let (ow, oh) = req.output;
        let multisampled = self.bind_msaa(req.output);
        let main = MainTarget {
            target,
            size: req.output,
            multisampled,
        };
        self.bind_main(&main);
        // Letterbox: scale scene px to output px uniformly, centred; outside is transparent.
        let k = (ow as f32 / scene.width as f32).min(oh as f32 / scene.height as f32);
        let ox = (ow as f32 - scene.width as f32 * k) / 2.0;
        let oy = (oh as f32 - scene.height as f32 * k) / 2.0;
        let viewport = Affine2::translate(ox, oy).then_after(Affine2::scale(k, k));
        self.gpu.clear([0.0; 4]);
        let bg = scene.background.premultiplied();
        self.gpu.fill_quad(
            affine6(viewport.then_after(Affine2::scale(scene.width as f32, scene.height as f32))),
            bg,
            BlendState::Over,
        );

        let world = world_matrices(scene, req.time);
        let t_ms = req.time.floor() as i64;
        for (i, el) in scene.elements.iter().enumerate() {
            if !el.is_active_at(t_ms) {
                continue;
            }
            let w = world[&el.id];
            let frame = Frame {
                k,
                viewport,
                world: &world,
                clip_base: None,
            };
            if matches!(el.content, Content::Adjustment) {
                self.draw_adjustment(el, req, w.opacity, &frame, &main, images, &mut stats)?;
                continue;
            }
            if !el.content.is_visual() {
                continue;
            }
            // A clipping mask shows only where its base (the nearest unclipped element below)
            // is; with the base off screen there is nothing to show.
            let clip_base = if el.clip_to_below {
                let base = scene.elements[..i].iter().rev().find(|b| !b.clip_to_below);
                match base {
                    Some(b) if b.is_active_at(t_ms) => Some(b.id),
                    _ => continue,
                }
            } else {
                None
            };
            let m = viewport.then_after(w.matrix);
            if needs_layer(el) {
                let frame = Frame { clip_base, ..frame };
                self.draw_layered(el, req, m, w.opacity, &frame, &main, images, &mut stats)?;
            } else {
                self.draw_element(el, req, m, w.opacity, Pass::All, images, &mut stats)?;
            }
        }
        if multisampled {
            if let Some(msaa) = self.msaa.as_ref() {
                self.gpu.resolve(msaa, target);
            }
            self.gpu.bind_target(target, req.output);
        }
        // Forget tessellated drawings of elements no longer in the scene.
        if !self.drawings.is_empty() {
            self.drawings
                .retain(|id, _| scene.elements.iter().any(|e| e.id == *id));
        }
        self.gpu.end_frame();
        Ok(stats)
    }

    fn bind_main(&mut self, main: &MainTarget<'_>) {
        match (main.multisampled, self.msaa.as_ref()) {
            (true, Some(m)) => self.gpu.bind_msaa(m),
            _ => self.gpu.bind_target(main.target, main.size),
        }
    }

    /// Renders into a new RGBA8 target of `req.output` size and reads it back (thumbnails, tests).
    pub fn render_to_rgba8(
        &mut self,
        req: &RenderRequest<'_>,
        images: &mut dyn ImageProvider,
    ) -> Result<Vec<u8>, RenderError> {
        let target = self
            .gpu
            .create_target(req.output.0, req.output.1, Format::Rgba8)?;
        let out = self
            .render(req, Some(&target), images)
            .and_then(|_| Ok(self.gpu.read_rgba8(&target)?));
        self.gpu.delete_target(target);
        out
    }

    /// Frees GPU copies of media no longer in use.
    pub fn evict_images(&mut self, keep: impl Fn(&Id) -> bool) {
        let drop: Vec<Id> = self.images.keys().filter(|id| !keep(id)).copied().collect();
        for id in drop {
            if let Some(t) = self.images.remove(&id) {
                self.gpu.delete_texture(t);
            }
        }
    }
}

fn affine6(m: Affine2) -> [f32; 6] {
    [m.a, m.b, m.c, m.d, m.e, m.f]
}
