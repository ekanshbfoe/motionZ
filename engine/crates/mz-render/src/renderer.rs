use std::collections::HashMap;

use mz_gpu::{
    BlendState, Format, Gpu, GpuError, GradientPaint, GradientShape, MeshPaint, MsaaTarget,
    RenderTarget, Texture,
};
use mz_model::content::Content;
use mz_model::paint::{Fill, Fit, Gradient, GradientKind, Stroke};
use mz_model::{Affine2, Color, Document, Element, EvalCtx, Id, MediaKind, Scene, Vec2};
use mz_vector::{strokeops, Mesh};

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
    /// Multisampling for the composite (0 = off). Export keeps the default; preview follows the device policy.
    msaa_samples: u32,
    msaa: Option<MsaaTarget>,
    /// Fonts available to text layers (the bundled font plus any the app registers).
    pub fonts: mz_text::FontStore,
}

impl Renderer {
    pub fn new(gpu: Gpu) -> Self {
        Renderer {
            gpu,
            images: HashMap::new(),
            msaa_samples: 4,
            msaa: None,
            fonts: mz_text::FontStore::with_bundled(),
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
        if !multisampled {
            self.gpu.bind_target(target, req.output);
        }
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
                Content::Text(t) => {
                    let Some(font) = self.fonts.resolve(&t.style.font) else {
                        continue;
                    };
                    let params = mz_text::TextParams {
                        size: t.style.size.sample(ctx).max(0.5),
                        weight: t.style.font.weight,
                        align: t.style.align,
                        wrap_width: t.style.wrap_width,
                        letter_spacing: t.style.letter_spacing.sample(ctx),
                        line_spacing: t.style.line_spacing.sample(ctx),
                    };
                    let Some(layout) = mz_text::layout(&font, &t.text, params) else {
                        continue;
                    };
                    // The text block is centred on the element origin.
                    let path = mz_text::text_path(
                        &font,
                        t.style.font.weight,
                        &layout,
                        -layout.width / 2.0,
                        -layout.height / 2.0,
                    );
                    let screen_scale = m.determinant().abs().sqrt().max(1e-3);
                    let tolerance = 0.2 / screen_scale;
                    // Outline under the fill: glyphs from variable fonts overlap, and drawing the stroke
                    // first hides their inner edges (the usual outlined-text look).
                    if let Some(st) = &el.decorations.stroke {
                        self.draw_stroke(&path, st, ctx, w.opacity, m, tolerance);
                    }
                    let bounds = [
                        -layout.width / 2.0,
                        -layout.height / 2.0,
                        layout.width / 2.0,
                        layout.height / 2.0,
                    ];
                    if let Some(paint) =
                        self.resolve_fill(&t.fill, el, req, w.opacity, bounds, images, &mut stats)?
                    {
                        let mesh = mz_vector::fill(&path, false, tolerance);
                        self.draw_paint(&mesh, m, &paint);
                        stats.layers_drawn += 1;
                    }
                }
                Content::Shape(s) => {
                    let (path, even_odd) = mz_vector::geometry_path(&s.geometry, ctx);
                    // Flatten finely enough for a quarter-pixel error at the on-screen size.
                    let screen_scale = m.determinant().abs().sqrt().max(1e-3);
                    let tolerance = 0.25 / screen_scale;
                    if !matches!(s.fill, Fill::None) {
                        let mesh = mz_vector::fill(&path, even_odd, tolerance);
                        if let Some(bounds) = mesh.bounds() {
                            if let Some(paint) = self.resolve_fill(
                                &s.fill, el, req, w.opacity, bounds, images, &mut stats,
                            )? {
                                self.draw_paint(&mesh, m, &paint);
                                stats.layers_drawn += 1;
                            }
                        }
                    }
                    if let Some(st) = &el.decorations.stroke {
                        self.draw_stroke(&path, st, ctx, w.opacity, m, tolerance);
                    }
                }
                Content::Media(media) => {
                    let fill = Fill::Media {
                        media: media.media,
                        fit: media.fit,
                        timing: media.timing.clone(),
                    };
                    let (fw, fh) = (media.size.x, media.size.y);
                    let bounds = [-fw / 2.0, -fh / 2.0, fw / 2.0, fh / 2.0];
                    if let Some(paint) =
                        self.resolve_fill(&fill, el, req, w.opacity, bounds, images, &mut stats)?
                    {
                        self.draw_paint(&Mesh::rect(fw, fh), m, &paint);
                        stats.layers_drawn += 1;
                    }
                }
                _ => {}
            }
        }
        if multisampled {
            if let Some(msaa) = self.msaa.as_ref() {
                self.gpu.resolve(msaa, target);
            }
            self.gpu.bind_target(target, req.output);
        }
        Ok(stats)
    }

    /// Turns a fill into GPU paint for a mesh whose local bounds are `bounds`
    /// (`[min_x, min_y, max_x, max_y]`). `None` when nothing should be drawn.
    #[allow(clippy::too_many_arguments)]
    fn resolve_fill(
        &mut self,
        fill: &Fill,
        el: &Element,
        req: &RenderRequest<'_>,
        opacity: f32,
        bounds: [f32; 4],
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<Option<Paint>, RenderError> {
        let ctx = el.ctx_at(req.time);
        Ok(match fill {
            Fill::None => None,
            Fill::Solid { color } => {
                let c: Color = color.sample(ctx);
                let a = (c.a * opacity).clamp(0.0, 1.0);
                (a > 0.0).then_some(Paint::Solid([c.r * a, c.g * a, c.b * a, a]))
            }
            Fill::Gradient(g) => Some(Paint::Gradient(gradient_paint(g, ctx, opacity, bounds))),
            Fill::Media { media, fit, timing } => {
                // Media missing from the document table is treated as a still image.
                let video = req
                    .document
                    .media
                    .get(media)
                    .filter(|m| m.kind == MediaKind::Video);
                let tex = if let Some(item) = video {
                    let mt = timing.media_time(el.span, item.duration_ms, req.time);
                    images.video_frame(&mut self.gpu, *media, mt)
                } else {
                    if !self.images.contains_key(media) {
                        if let Some((iw, ih, px)) = images.image(*media) {
                            let tex = self.gpu.upload_rgba8(iw, ih, &px, false)?;
                            self.images.insert(*media, tex);
                            stats.textures_uploaded += 1;
                        }
                    }
                    self.images.get(media).cloned()
                };
                tex.map(|texture| {
                    let uv = fit_uv(
                        bounds,
                        Vec2::new(texture.width as f32, texture.height as f32),
                        *fit,
                    );
                    Paint::Texture {
                        texture,
                        uv,
                        tint: [opacity; 4],
                    }
                })
            }
        })
    }

    /// Strokes `path` with trim, dashes and line-end decorations applied (in that order: ends sit
    /// on the trimmed line, and dashes do not cut them).
    fn draw_stroke(
        &mut self,
        path: &mz_vector::Path,
        st: &Stroke,
        ctx: EvalCtx,
        opacity: f32,
        m: Affine2,
        tolerance: f32,
    ) {
        let c = st.color.sample(ctx);
        let a = (c.a * opacity).clamp(0.0, 1.0);
        let width = st.width.sample(ctx);
        if a <= 0.0 || width <= 0.0 {
            return;
        }
        let rgba = [c.r * a, c.g * a, c.b * a, a];
        let style = mz_vector::StrokeStyle {
            width,
            cap: st.cap,
            join: st.join,
            miter_limit: 4.0,
        };
        let trimmed;
        let mut line = path;
        if let Some(t) = &st.trim {
            trimmed = strokeops::trim(
                path,
                t.start.sample(ctx),
                t.end.sample(ctx),
                t.offset.sample(ctx),
            );
            line = &trimmed;
        }
        let ends = strokeops::line_ends(line, st.start, st.end, width * st.end_scale);
        let dashed;
        if !st.dashes.is_empty() {
            dashed = strokeops::dash(line, &st.dashes, st.dash_offset.sample(ctx));
            line = &dashed;
        }
        let draw = |gpu: &mut Gpu, mesh: Mesh| {
            gpu.draw_mesh(
                &mesh.positions,
                &mesh.indices,
                affine6(m),
                rgba,
                BlendState::Over,
            );
        };
        draw(&mut self.gpu, mz_vector::stroke(line, style, tolerance));
        draw(
            &mut self.gpu,
            mz_vector::stroke(&ends.stroke, style, tolerance),
        );
        draw(&mut self.gpu, mz_vector::fill(&ends.fill, false, tolerance));
    }

    fn draw_paint(&mut self, mesh: &Mesh, m: Affine2, paint: &Paint) {
        let p = match paint {
            Paint::Solid(c) => MeshPaint::Solid(*c),
            Paint::Gradient(g) => MeshPaint::Gradient(g),
            Paint::Texture { texture, uv, tint } => MeshPaint::Texture {
                texture,
                uv: *uv,
                tint: *tint,
            },
        };
        self.gpu.draw_mesh_paint(
            &mesh.positions,
            &mesh.indices,
            affine6(m),
            p,
            BlendState::Over,
        );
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

/// A fill resolved for one frame.
enum Paint {
    Solid([f32; 4]),
    Gradient(GradientPaint),
    Texture {
        texture: Texture,
        uv: [f32; 6],
        tint: [f32; 4],
    },
}

/// Maps local coordinates to texture coordinates so a `tex`-sized image sits in the `bounds`
/// rectangle according to `fit` (centred; `Fill` overflows and is clipped by the mesh).
fn fit_uv(bounds: [f32; 4], tex: Vec2, fit: Fit) -> [f32; 6] {
    let (bw, bh) = (bounds[2] - bounds[0], bounds[3] - bounds[1]);
    let (cx, cy) = ((bounds[0] + bounds[2]) / 2.0, (bounds[1] + bounds[3]) / 2.0);
    let (sw, sh) = match fit {
        Fit::Stretch => (bw, bh),
        Fit::Fit | Fit::Fill => {
            let (kx, ky) = (bw / tex.x.max(1.0), bh / tex.y.max(1.0));
            let k = if fit == Fit::Fit {
                kx.min(ky)
            } else {
                kx.max(ky)
            };
            (tex.x * k, tex.y * k)
        }
    };
    let (sw, sh) = (sw.max(1e-6), sh.max(1e-6));
    [
        1.0 / sw,
        0.0,
        0.0,
        1.0 / sh,
        -(cx - sw / 2.0) / sw,
        -(cy - sh / 2.0) / sh,
    ]
}

/// Evaluates a gradient at `ctx`; its points are normalised to `bounds`.
fn gradient_paint(g: &Gradient, ctx: EvalCtx, opacity: f32, bounds: [f32; 4]) -> GradientPaint {
    let at = |n: Vec2| {
        [
            bounds[0] + n.x * (bounds[2] - bounds[0]),
            bounds[1] + n.y * (bounds[3] - bounds[1]),
        ]
    };
    let mut stops: Vec<(f32, [f32; 4])> = g
        .stops
        .iter()
        .map(|s| {
            let c: Color = s.color.sample(ctx);
            let a = (c.a * opacity).clamp(0.0, 1.0);
            (s.at.clamp(0.0, 1.0), [c.r * a, c.g * a, c.b * a, a])
        })
        .collect();
    stops.sort_by(|a, b| a.0.total_cmp(&b.0));
    stops.truncate(mz_gpu::MAX_GRADIENT_STOPS);
    GradientPaint {
        shape: match g.kind {
            GradientKind::Linear => GradientShape::Linear,
            GradientKind::Radial => GradientShape::Radial,
            GradientKind::Sweep => GradientShape::Sweep,
        },
        start: at(g.start.sample(ctx)),
        end: at(g.end.sample(ctx)),
        stops,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn apply(uv: [f32; 6], x: f32, y: f32) -> (f32, f32) {
        (uv[0] * x + uv[2] * y + uv[4], uv[1] * x + uv[3] * y + uv[5])
    }

    #[test]
    fn fit_uv_places_texture() {
        let b = [-50.0, -25.0, 50.0, 25.0];
        // Stretch: corners map to texture corners.
        let s = fit_uv(b, Vec2::new(10.0, 10.0), Fit::Stretch);
        assert_eq!(apply(s, -50.0, -25.0), (0.0, 0.0));
        assert_eq!(apply(s, 50.0, 25.0), (1.0, 1.0));
        // Fill a square texture into a 2:1 frame: full width, the middle half of the height.
        let f = fit_uv(b, Vec2::new(10.0, 10.0), Fit::Fill);
        assert_eq!(apply(f, -50.0, -25.0), (0.0, 0.25));
        assert_eq!(apply(f, 50.0, 25.0), (1.0, 0.75));
        // Fit: full height, with the sides outside the texture (transparent).
        let t = fit_uv(b, Vec2::new(10.0, 10.0), Fit::Fit);
        assert_eq!(apply(t, 0.0, -25.0), (0.5, 0.0));
        assert!(apply(t, -50.0, 0.0).0 < 0.0);
    }
}
