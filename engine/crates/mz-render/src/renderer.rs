use std::collections::HashMap;

use mz_gpu::{BlendState, Format, Gpu, GpuError, RenderTarget, Texture};
use mz_model::content::{Content, Geometry};
use mz_model::paint::{Fill, Fit};
use mz_model::{Affine2, Color, Document, Id, MediaKind, Scene, Vec2};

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
}

impl Renderer {
    pub fn new(gpu: Gpu) -> Self {
        Renderer {
            gpu,
            images: HashMap::new(),
        }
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
        self.gpu.bind_target(target, req.output);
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
        for el in &scene.elements {
            if !el.is_active_at(t_ms) || !el.content.is_visual() {
                continue;
            }
            let w = world[&el.id];
            let m = viewport.then_after(w.matrix);
            let ctx = el.ctx_at(req.time);
            match &el.content {
                Content::Shape(s) => {
                    let Geometry::Rect { size, .. } = &s.geometry else {
                        continue;
                    };
                    let size = size.sample(ctx);
                    if let Some(rgba) = solid(&s.fill, ctx, w.opacity) {
                        self.gpu
                            .fill_quad(affine6(centred(m, size)), rgba, BlendState::Over);
                        stats.layers_drawn += 1;
                    }
                }
                Content::Media(media)
                    if req
                        .document
                        .media
                        .get(&media.media)
                        .is_some_and(|m| m.kind == MediaKind::Video) =>
                {
                    let item = &req.document.media[&media.media];
                    let mt = media.timing.media_time(el.span, item.duration_ms, req.time);
                    if let Some(tex) = images.video_frame(&mut self.gpu, media.media, mt) {
                        let quad = fitted(
                            m,
                            media.size,
                            Vec2::new(tex.width as f32, tex.height as f32),
                            media.fit,
                        );
                        let a = w.opacity;
                        self.gpu.draw_quad(mz_gpu::QuadDraw {
                            texture: &tex,
                            transform: affine6(quad),
                            tint: [a, a, a, a],
                            blend: BlendState::Over,
                        });
                        stats.layers_drawn += 1;
                    }
                }
                Content::Media(media) => {
                    if !self.images.contains_key(&media.media) {
                        if let Some((iw, ih, px)) = images.image(media.media) {
                            let tex = self.gpu.upload_rgba8(iw, ih, &px, false)?;
                            self.images.insert(media.media, tex);
                            stats.textures_uploaded += 1;
                        }
                    }
                    if let Some(tex) = self.images.get(&media.media) {
                        let quad = fitted(
                            m,
                            media.size,
                            Vec2::new(tex.width as f32, tex.height as f32),
                            media.fit,
                        );
                        let a = w.opacity;
                        self.gpu.draw_quad(mz_gpu::QuadDraw {
                            texture: tex,
                            transform: affine6(quad),
                            tint: [a, a, a, a],
                            blend: BlendState::Over,
                        });
                        stats.layers_drawn += 1;
                    }
                }
                _ => {}
            }
        }
        Ok(stats)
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

/// The unit square mapped to a `size` rectangle centred on the element origin.
fn centred(m: Affine2, size: Vec2) -> Affine2 {
    m.then_after(Affine2::translate(-size.x / 2.0, -size.y / 2.0))
        .then_after(Affine2::scale(size.x, size.y))
}

/// Places a texture of `tex` size inside a `frame` rectangle centred on the origin.
/// `Fill` crops by drawing a larger quad; until clipping lands (P9) it is drawn uncropped.
fn fitted(m: Affine2, frame: Vec2, tex: Vec2, fit: Fit) -> Affine2 {
    let size = match fit {
        Fit::Stretch => frame,
        Fit::Fit | Fit::Fill => {
            let s = if fit == Fit::Fit {
                (frame.x / tex.x).min(frame.y / tex.y)
            } else {
                (frame.x / tex.x).max(frame.y / tex.y)
            };
            Vec2::new(tex.x * s, tex.y * s)
        }
    };
    centred(m, size)
}

fn solid(fill: &Fill, ctx: mz_model::EvalCtx, opacity: f32) -> Option<[f32; 4]> {
    match fill {
        Fill::Solid { color } => {
            let c: Color = color.sample(ctx);
            let a = (c.a * opacity).clamp(0.0, 1.0);
            Some([c.r * a, c.g * a, c.b * a, a])
        }
        _ => None,
    }
}
