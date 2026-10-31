use std::collections::HashMap;

use mz_gpu::{
    BlendState, Format, Gpu, GpuError, GradientPaint, GradientShape, MeshPaint, MsaaTarget,
    RenderTarget, Texture,
};
use mz_model::content::{BrushTool, Content, DrawingContent, Precompose, TextContent};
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
    /// Layers skipped because they failed to draw (only with [`Renderer::keep_going`]).
    pub layers_failed: u32,
}

pub struct Renderer {
    pub gpu: Gpu,
    /// Skip a layer that fails to draw instead of failing the frame. The preview wants the
    /// rest of the picture; an export must stop rather than leave a layer out silently.
    pub keep_going: bool,
    /// Why the last skipped layer failed (see [`Renderer::take_layer_error`]).
    layer_error: Option<String>,
    images: HashMap<Id, Texture>,
    /// Stills that failed to load or upload; not retried until their media is evicted.
    failed_images: std::collections::HashSet<Id>,
    /// Uploaded LUT strips and their sizes, by media id.
    luts: HashMap<Id, (Texture, u32)>,
    /// Bundled images of Gold effects, uploaded on first use (None: missing or unreadable).
    am_images: HashMap<String, Option<Texture>>,
    /// Tessellated drawing strokes per element, keyed by a hash of the strokes and tolerance.
    drawings: HashMap<Id, (u64, Vec<Mesh>)>,
    /// Multisampling for the composite (0 = off). Export keeps the default; preview follows the device policy.
    msaa_samples: u32,
    msaa: Option<MsaaTarget>,
    /// Fixed-size group images from the last frames, by element id (see [`GroupImage`]).
    groups: HashMap<Id, GroupImage>,
    /// Fonts available to text layers (the bundled font plus any the app registers).
    pub fonts: mz_text::FontStore,
    /// Effect detail, 0..1: 1 in export; the preview follows the device policy. Effects may only
    /// spend fewer samples with it, never change their look.
    pub effect_lod: f32,
}

mod am;
mod camera;
pub(crate) mod content;
mod effects;
mod layers;
mod native;

use am::*;
use content::*;
use effects::*;
use layers::*;

impl Renderer {
    pub fn new(gpu: Gpu) -> Self {
        Renderer {
            gpu,
            keep_going: false,
            layer_error: None,
            images: HashMap::new(),
            failed_images: Default::default(),
            drawings: HashMap::new(),
            luts: HashMap::new(),
            am_images: HashMap::new(),
            msaa_samples: 4,
            msaa: None,
            groups: HashMap::new(),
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

    /// Makes sure the multisampled composite target exists for `size`, when enabled and
    /// supported.
    fn ensure_msaa(&mut self, size: (u32, u32)) -> bool {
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
        // The composite target leaves `self` for the frame so nested layers can stand in for it.
        let msaa = if self.ensure_msaa(req.output) {
            self.msaa.take()
        } else {
            None
        };
        let main = MainTarget {
            target,
            msaa: msaa.as_ref(),
            size: req.output,
        };
        self.bind_main(&main);
        // Letterbox: scale scene px to output px uniformly, centred; outside is transparent.
        let k = (ow as f32 / scene.width as f32).min(oh as f32 / scene.height as f32);
        let ox = (ow as f32 - scene.width as f32 * k) / 2.0;
        let oy = (oh as f32 - scene.height as f32 * k) / 2.0;
        let viewport = Affine2::translate(ox, oy).then_after(Affine2::scale(k, k));
        self.gpu.clear([0.0; 4]);
        let result = self.draw_scene(req, viewport, 1.0, true, &main, images, &mut stats);
        if let Some(m) = &msaa {
            self.gpu.resolve(m, target);
            self.gpu.bind_target(target, req.output);
        }
        self.msaa = msaa;
        result?;
        // Forget tessellated drawings of elements no longer in the scene (or its groups).
        if !self.drawings.is_empty() {
            self.drawings.retain(|id, _| scene.find_deep(*id).is_some());
        }
        // Keep only group images this frame drew.
        let stale: Vec<Id> = self
            .groups
            .iter()
            .filter(|(_, g)| !g.used)
            .map(|(id, _)| *id)
            .collect();
        for id in stale {
            if let Some(g) = self.groups.remove(&id) {
                self.gpu.release_target(g.image);
            }
        }
        for g in self.groups.values_mut() {
            g.used = false;
        }
        self.gpu.end_frame();
        Ok(stats)
    }

    /// Draws `req.scene` at `req.time` with `base` mapping scene px to target px. Used for the
    /// root scene and for nested scenes (groups), whose elements get `opacity` on top of their
    /// own.
    #[allow(clippy::too_many_arguments)]
    fn draw_scene(
        &mut self,
        req: &RenderRequest<'_>,
        base: Affine2,
        opacity: f32,
        background: bool,
        main: &MainTarget<'_>,
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<(), RenderError> {
        let scene = req.scene;
        if background {
            let bg = scene.background.premultiplied().map(|c| c * opacity);
            self.gpu.fill_quad(
                affine6(base.then_after(Affine2::scale(scene.width as f32, scene.height as f32))),
                bg,
                BlendState::Over,
            );
        }
        // Scene px → output px, for effect sizes.
        let k = base.determinant().abs().sqrt();
        let world = world_matrices(scene, req.time);
        let t_ms = req.time.floor() as i64;
        // A camera (or any tilted layer) puts the scene in 3D: visual elements are then drawn
        // through it, back to front between adjustment layers.
        let tilted = scene
            .elements
            .iter()
            .any(|e| e.is_active_at(t_ms) && camera::is_tilted(e, e.ctx_at(req.time)));
        let cam = camera::Camera::for_scene(scene, t_ms, req.time, tilted);
        let parent_of = |el: &Element| {
            el.parent
                .and_then(|p| world.get(&p))
                .map_or(Affine2::IDENTITY, |w| w.matrix)
        };
        let mut order: Vec<usize> = (0..scene.elements.len()).collect();
        if let Some(cam) = &cam {
            let depth = |i: usize| {
                let el = &scene.elements[i];
                let ctx = el.ctx_at(req.time);
                self.local_bounds(el, ctx)
                    .map_or(0.0, |b| camera::depth(cam, el, ctx, parent_of(el), b))
            };
            for run in
                order.split_mut(|&i| matches!(scene.elements[i].content, Content::Adjustment))
            {
                let mut keyed: Vec<(f32, usize)> = run.iter().map(|&i| (depth(i), i)).collect();
                keyed.sort_by(|a, b| b.0.total_cmp(&a.0));
                for (slot, (_, i)) in run.iter_mut().zip(keyed) {
                    *slot = i;
                }
            }
        }
        for i in order {
            let el = &scene.elements[i];
            if !el.is_active_at(t_ms) {
                continue;
            }
            // Time Quantization draws the element (and its effects) at a stepped time.
            let quant = crate::native::quantized_time(el, req.time);
            let stepped = quant.map(|q| world_matrices(scene, q));
            let at_step;
            let req = match quant {
                Some(q) => {
                    at_step = RenderRequest {
                        document: req.document,
                        scene: req.scene,
                        time: q,
                        output: req.output,
                    };
                    &at_step
                }
                None => req,
            };
            let world = stepped.as_ref().unwrap_or(&world);
            let w = world[&el.id];
            let o = w.opacity * opacity;
            let frame = Frame {
                k,
                viewport: base,
                world,
                clip_base: None,
            };
            if matches!(el.content, Content::Adjustment) {
                let r = self.draw_adjustment(el, req, o, &frame, main, images, stats);
                self.skip_failed(r, main, stats)?;
                continue;
            }
            if !el.content.is_visual() {
                continue;
            }
            // A clipping mask shows only where its base (the nearest unclipped element below)
            // is; with the base off screen there is nothing to show.
            let clip_base = if el.clip_to_below {
                let below = scene.elements[..i].iter().rev().find(|b| !b.clip_to_below);
                match below {
                    Some(b) if b.is_active_at(t_ms) => Some(b.id),
                    _ => continue,
                }
            } else {
                None
            };
            if let Some(cam) = &cam {
                if clip_base.is_none() {
                    let r = self.draw_3d(el, req, cam, parent_of(el), base, o, main, images, stats);
                    self.skip_failed(r, main, stats)?;
                    continue;
                }
            }
            let m = base.then_after(w.matrix);
            let r = if needs_layer(el) {
                let frame = Frame { clip_base, ..frame };
                self.draw_layered(el, req, m, o, &frame, main, images, stats)
            } else {
                self.draw_element(el, req, m, o, Pass::All, main, images, stats)
            };
            self.skip_failed(r, main, stats)?;
        }
        Ok(())
    }

    /// With [`Renderer::keep_going`], records a layer's failure and carries on drawing on the
    /// main target; otherwise passes the failure on.
    fn skip_failed(
        &mut self,
        r: Result<(), RenderError>,
        main: &MainTarget<'_>,
        stats: &mut FrameStats,
    ) -> Result<(), RenderError> {
        match r {
            Err(e) if self.keep_going => {
                stats.layers_failed += 1;
                self.layer_error = Some(e.to_string());
                self.bind_main(main);
                Ok(())
            }
            r => r,
        }
    }

    /// Forgets cached fixed-resolution group images: they were drawn with the old fonts or
    /// quality and would otherwise show until the playhead moves.
    pub fn invalidate_groups(&mut self) {
        for (_, g) in self.groups.drain() {
            self.gpu.release_target(g.image);
        }
    }

    /// Why a layer was last skipped, once.
    pub fn take_layer_error(&mut self) -> Option<String> {
        self.layer_error.take()
    }

    fn bind_main(&mut self, main: &MainTarget<'_>) {
        match main.msaa {
            Some(m) => self.gpu.bind_msaa(m),
            None => self.gpu.bind_target(main.target, main.size),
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
        self.failed_images.retain(|id| keep(id));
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
