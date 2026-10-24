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

    /// Draws one element's content with transform `m`. `Pass` picks fill, stroke or both.
    #[allow(clippy::too_many_arguments)]
    fn draw_element(
        &mut self,
        el: &Element,
        req: &RenderRequest<'_>,
        m: Affine2,
        opacity: f32,
        pass: Pass,
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<(), RenderError> {
        let ctx = el.ctx_at(req.time);
        let screen_scale = m.determinant().abs().sqrt().max(1e-3);
        let stroke = el.decorations.stroke.as_ref().filter(|_| pass.strokes());
        // Inside and outside strokes are drawn twice as wide, then masked to the fill's shape.
        let stroke_scale = if pass == Pass::StrokeAligned {
            2.0
        } else {
            1.0
        };
        match &el.content {
            Content::Text(t) => {
                let Some(face) = self.fonts.resolve(&t.style.font) else {
                    return Ok(());
                };
                let layout = mz_text::layout(&self.fonts, face, &t.text, text_params(t, ctx));
                // COLR "current colour" layers follow a solid fill; otherwise white.
                let foreground = match &t.fill {
                    Fill::Solid { color } => {
                        let c: Color = color.sample(ctx);
                        [c.r, c.g, c.b, c.a]
                    }
                    _ => [1.0; 4],
                };
                // The text block is centred on the element origin.
                let geometry = mz_text::text_geometry(
                    &self.fonts,
                    &layout,
                    t.style.font.weight,
                    foreground,
                    -layout.width / 2.0,
                    -layout.height / 2.0,
                );
                let path = geometry.mono;
                let tolerance = 0.2 / screen_scale;
                // Outline under the fill: glyphs from variable fonts overlap, and drawing the stroke
                // first hides their inner edges (the usual outlined-text look).
                if let Some(st) = stroke {
                    self.draw_stroke(&path, st, stroke_scale, ctx, opacity, m, tolerance);
                }
                if pass.fills() {
                    let bounds = [
                        -layout.width / 2.0,
                        -layout.height / 2.0,
                        layout.width / 2.0,
                        layout.height / 2.0,
                    ];
                    let fill = pass.fill_override(&t.fill);
                    if let Some(paint) =
                        self.resolve_fill(fill, el, req, opacity, bounds, images, stats)?
                    {
                        let mesh = mz_vector::fill(&path, false, tolerance);
                        self.draw_paint(&mesh, m, &paint);
                        stats.layers_drawn += 1;
                    }
                    // Colour glyphs (emoji) keep their own paint.
                    for layer in &geometry.color {
                        let mesh = mz_vector::fill(&layer.path, false, tolerance);
                        let paint = if pass == Pass::Mask {
                            Paint::Solid([1.0; 4])
                        } else {
                            glyph_paint(&layer.paint, opacity)
                        };
                        self.draw_paint(&mesh, m, &paint);
                    }
                }
            }
            Content::Shape(s) => {
                let (path, even_odd) = mz_vector::geometry_path(&s.geometry, ctx);
                // Flatten finely enough for a quarter-pixel error at the on-screen size.
                let tolerance = 0.25 / screen_scale;
                let fill = pass.fill_override(&s.fill);
                if pass.fills() && !matches!(fill, Fill::None) {
                    let mesh = mz_vector::fill(&path, even_odd, tolerance);
                    if let Some(bounds) = mesh.bounds() {
                        if let Some(paint) =
                            self.resolve_fill(fill, el, req, opacity, bounds, images, stats)?
                        {
                            self.draw_paint(&mesh, m, &paint);
                            stats.layers_drawn += 1;
                        }
                    }
                }
                if let Some(st) = stroke {
                    self.draw_stroke(&path, st, stroke_scale, ctx, opacity, m, tolerance);
                }
            }
            Content::Drawing(d) if pass.fills() => {
                // Fine enough for a quarter pixel at the on-screen size; bucketed so the cache
                // survives small scale changes.
                let tolerance = (0.25 / screen_scale).log2().floor().exp2();
                let key = drawing_key(d, tolerance);
                if self.drawings.get(&el.id).is_none_or(|(k, _)| *k != key) {
                    let meshes = d
                        .strokes
                        .iter()
                        .map(|st| {
                            mz_vector::fill(
                                &mz_vector::brush::brush_path(st, tolerance),
                                false,
                                tolerance,
                            )
                        })
                        .collect();
                    self.drawings.insert(el.id, (key, meshes));
                }
                let (_, meshes) = &self.drawings[&el.id];
                for (st, mesh) in d.strokes.iter().zip(meshes) {
                    let (rgba, blend) = match st.tool {
                        BrushTool::Eraser => ([0.0, 0.0, 0.0, 1.0], BlendState::DestinationOut),
                        // A marker is translucent; its outline is one union, so it never
                        // darkens where it crosses itself.
                        BrushTool::Marker => {
                            (premul(st.color, opacity * MARKER_ALPHA), BlendState::Over)
                        }
                        BrushTool::Pen | BrushTool::Brush => {
                            (premul(st.color, opacity), BlendState::Over)
                        }
                    };
                    let rgba = if pass == Pass::Mask { [1.0; 4] } else { rgba };
                    self.gpu
                        .draw_mesh(&mesh.positions, &mesh.indices, affine6(m), rgba, blend);
                }
                stats.layers_drawn += 1;
            }
            Content::Media(media) if pass.fills() => {
                let fill = Fill::Media {
                    media: media.media,
                    fit: media.fit,
                    timing: media.timing.clone(),
                };
                let fill = pass.fill_override(&fill);
                let (fw, fh) = (media.size.x, media.size.y);
                let bounds = [-fw / 2.0, -fh / 2.0, fw / 2.0, fh / 2.0];
                if let Some(paint) =
                    self.resolve_fill(fill, el, req, opacity, bounds, images, stats)?
                {
                    self.draw_paint(&Mesh::rect(fw, fh), m, &paint);
                    stats.layers_drawn += 1;
                }
            }
            _ => {}
        }
        Ok(())
    }

    /// Element-local bounds of everything the element draws (fill, stroke and line ends), or
    /// `None` when it draws nothing.
    fn local_bounds(&self, el: &Element, ctx: EvalCtx) -> Option<[f32; 4]> {
        let base = match &el.content {
            Content::Text(t) => {
                let face = self.fonts.resolve(&t.style.font)?;
                let l = mz_text::layout(&self.fonts, face, &t.text, text_params(t, ctx));
                [
                    -l.width / 2.0,
                    -l.height / 2.0,
                    l.width / 2.0,
                    l.height / 2.0,
                ]
            }
            Content::Shape(s) => {
                mz_vector::path_bounds(&mz_vector::geometry_path(&s.geometry, ctx).0)?
            }
            Content::Media(m) => [
                -m.size.x / 2.0,
                -m.size.y / 2.0,
                m.size.x / 2.0,
                m.size.y / 2.0,
            ],
            Content::Drawing(d) => mz_vector::brush::strokes_bounds(&d.strokes)?,
            _ => return None,
        };
        let pad = el.decorations.stroke.as_ref().map_or(0.0, |st| {
            // Miter joins reach up to half the miter limit times the width; line ends scale too.
            st.width.sample(ctx).abs() * (2.0 + st.end_scale)
        });
        Some([base[0] - pad, base[1] - pad, base[2] + pad, base[3] + pad])
    }

    /// Draws an element through an offscreen layer: its shadow, glow, the element itself and
    /// its borders, in that order, all computed from the layer's alpha.
    #[allow(clippy::too_many_arguments)]
    fn draw_layered(
        &mut self,
        el: &Element,
        req: &RenderRequest<'_>,
        m: Affine2,
        opacity: f32,
        frame: &Frame<'_>,
        main: &MainTarget<'_>,
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<(), RenderError> {
        let k = frame.k;
        let ctx = el.ctx_at(req.time);
        let d = &el.decorations;
        let Some(local) = self.local_bounds(el, ctx) else {
            return Ok(());
        };
        // Effect sizes are scene pixels, so preview and export look the same at any resolution.
        let shadow = d.shadow.as_ref().map(|s| {
            let off = s.offset.sample(ctx);
            ShadowFx {
                color: s.color.sample(ctx),
                offset: (off.x * k, off.y * k),
                sigma: s.blur.sample(ctx).max(0.0) * k / 2.0,
                spread: s.spread.sample(ctx) * k,
            }
        });
        let glow = d.glow.as_ref().map(|g| GlowFx {
            color: g.color.sample(ctx),
            sigma: g.radius.sample(ctx).max(0.0) * k / 2.0,
            intensity: g.intensity.sample(ctx).max(0.0),
        });
        let bands = border_bands(&d.borders, ctx, k);
        let mut margin: f32 = 2.0;
        if let Some(s) = &shadow {
            margin = margin.max(
                s.offset.0.abs().max(s.offset.1.abs()) + 3.0 * s.sigma + s.spread.max(0.0) + 2.0,
            );
        }
        if let Some(g) = &glow {
            margin = margin.max(3.0 * g.sigma + 2.0);
        }
        for (_, band) in &bands {
            margin = margin.max(band.band.1 + band.feather.1 + 2.0);
        }
        // Effects in order; their margins add up (a blur after a blur spreads further).
        let fx: Vec<ActiveEffect<'_>> = el
            .effects
            .iter()
            .filter(|e| e.enabled)
            .filter_map(|e| {
                let def = mz_effects::registry().get(&e.effect)?;
                Some(ActiveEffect {
                    def,
                    values: def.values(e, ctx, k),
                })
            })
            .collect();
        let extent = {
            let s = m.determinant().abs().sqrt();
            (local[2] - local[0]).max(local[3] - local[1]) * s
        };
        margin += fx
            .iter()
            .map(|f| f.def.margin_px(&f.values, k, extent))
            .sum::<f32>();
        // Time effects draw the element where it was at other times, so their layer covers the
        // whole output.
        let timed = fx.iter().any(|f| {
            f.def
                .passes
                .iter()
                .any(|p| matches!(p.kind, mz_effects::PassKind::Time { .. }))
        });
        let rect = if timed {
            Some((0, 0, main.size.0, main.size.1))
        } else {
            layer_rect(local, m, margin, main.size)
        };
        let Some((x0, y0, lw, lh)) = rect else {
            return Ok(());
        };
        let to_layer = Affine2::translate(-(x0 as f32), -(y0 as f32)).then_after(m);
        let aligned = d
            .stroke
            .as_ref()
            .is_some_and(|s| s.align != StrokeAlign::Center);

        // The element at full opacity (opacity applies when compositing).
        let layer = self.render_layer(lw, lh, |r| {
            let pass = if aligned { Pass::FillOnly } else { Pass::All };
            r.draw_element(el, req, to_layer, 1.0, pass, images, stats)
        })?;
        if aligned {
            let st = d.stroke.as_ref().unwrap();
            let stroke = self.render_layer(lw, lh, |r| {
                r.draw_element(el, req, to_layer, 1.0, Pass::StrokeAligned, images, stats)
            })?;
            let mask = self.render_layer(lw, lh, |r| {
                r.draw_element(el, req, to_layer, 1.0, Pass::Mask, images, stats)
            })?;
            let full = [lw as f32, 0.0, 0.0, lh as f32, 0.0, 0.0];
            self.gpu.bind_target(Some(&stroke), (lw, lh));
            self.gpu.draw_quad(mz_gpu::QuadDraw {
                texture: &mask.texture,
                transform: full,
                tint: [1.0; 4],
                blend: if st.align == StrokeAlign::Inside {
                    BlendState::DestinationIn
                } else {
                    BlendState::DestinationOut
                },
            });
            self.gpu.bind_target(Some(&layer), (lw, lh));
            self.gpu.draw_quad(mz_gpu::QuadDraw {
                texture: &stroke.texture,
                transform: full,
                tint: [1.0; 4],
                blend: BlendState::Over,
            });
            self.gpu.release_target(stroke);
            self.gpu.release_target(mask);
        }
        let layer = match frame.clip_base {
            Some(base) => {
                let area = LayerArea {
                    x0,
                    y0,
                    w: lw,
                    h: lh,
                };
                if let Some(b) = self.render_alone(base, req, frame, area, images, stats)? {
                    self.gpu.bind_target(Some(&layer), (lw, lh));
                    self.gpu.draw_quad(mz_gpu::QuadDraw {
                        texture: &b.texture,
                        transform: [lw as f32, 0.0, 0.0, lh as f32, 0.0, 0.0],
                        tint: [1.0; 4],
                        blend: BlendState::DestinationIn,
                    });
                    self.gpu.release_target(b);
                }
                layer
            }
            None => layer,
        };
        let layer = if fx.is_empty() {
            layer
        } else {
            let area = LayerArea {
                x0,
                y0,
                w: lw,
                h: lh,
            };
            let subject = Some(el);
            self.apply_effects(
                layer,
                &fx,
                ctx.seconds as f32,
                frame,
                req,
                area,
                subject,
                images,
                stats,
            )?
        };

        // Image passes, then composite onto the main target.
        let need_sdf = !bands.is_empty() || shadow.as_ref().is_some_and(|s| s.spread != 0.0);
        let seeds = if need_sdf {
            Some(self.gpu.seed_maps(&layer.texture)?)
        } else {
            None
        };
        let shadow_tex = match (&shadow, &seeds) {
            (Some(s), Some(seeds)) if s.spread != 0.0 => {
                let grown = self.gpu.spread(&layer.texture, seeds, s.spread)?;
                let b = self.gpu.blur(&grown.texture, s.sigma)?;
                self.gpu.release_target(grown);
                Some(b)
            }
            (Some(s), _) => Some(self.gpu.blur(&layer.texture, s.sigma)?),
            _ => None,
        };
        let glow_tex = match &glow {
            Some(g) => Some(self.gpu.blur(&layer.texture, g.sigma)?),
            None => None,
        };
        self.bind_main(main);
        let place = |dx: f32, dy: f32| {
            [
                lw as f32,
                0.0,
                0.0,
                lh as f32,
                x0 as f32 + dx,
                y0 as f32 + dy,
            ]
        };
        if let (Some(s), Some(t)) = (&shadow, &shadow_tex) {
            let c = premul(s.color, opacity);
            self.gpu
                .draw_alpha_tint(&t.texture, place(s.offset.0, s.offset.1), c, 1.0)?;
        }
        if let (Some(g), Some(t)) = (&glow, &glow_tex) {
            let c = premul(g.color, opacity);
            self.gpu
                .draw_alpha_tint(&t.texture, place(0.0, 0.0), c, g.intensity)?;
        }
        let area = LayerArea {
            x0,
            y0,
            w: lw,
            h: lh,
        };
        self.composite(el.blend, &layer.texture, area, opacity, main)?;
        if let Some(seeds) = &seeds {
            for (color, band) in &bands {
                let c = premul(*color, opacity);
                self.gpu
                    .draw_border(&layer.texture, seeds, place(0.0, 0.0), *band, c)?;
            }
        }
        for t in [shadow_tex, glow_tex].into_iter().flatten() {
            self.gpu.release_target(t);
        }
        if let Some(seeds) = seeds {
            self.gpu.release_seed_maps(seeds);
        }
        self.gpu.release_target(layer);
        Ok(())
    }

    /// Runs an adjustment layer's effects on everything composited below it.
    #[allow(clippy::too_many_arguments)]
    fn draw_adjustment(
        &mut self,
        el: &Element,
        req: &RenderRequest<'_>,
        opacity: f32,
        frame: &Frame<'_>,
        main: &MainTarget<'_>,
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<(), RenderError> {
        let ctx = el.ctx_at(req.time);
        let fx: Vec<ActiveEffect<'_>> = el
            .effects
            .iter()
            .filter(|e| e.enabled)
            .filter_map(|e| {
                let def = mz_effects::registry().get(&e.effect)?;
                Some(ActiveEffect {
                    def,
                    values: def.values(e, ctx, frame.k),
                })
            })
            .collect();
        if fx.is_empty() || opacity <= 0.0 {
            return Ok(());
        }
        let area = LayerArea {
            x0: 0,
            y0: 0,
            w: main.size.0,
            h: main.size.1,
        };
        let surface = match (main.multisampled, self.msaa.as_ref(), main.target) {
            (true, Some(m), _) => mz_gpu::fx::Surface::Msaa(m),
            (_, _, Some(t)) => mz_gpu::fx::Surface::Target(t),
            _ => mz_gpu::fx::Surface::Window,
        };
        let below = self
            .gpu
            .copy_region(surface, main.size, (0, 0, area.w, area.h))?;
        let out = self.apply_effects(
            below,
            &fx,
            ctx.seconds as f32,
            frame,
            req,
            area,
            None,
            images,
            stats,
        )?;
        self.bind_main(main);
        // Normal at full opacity replaces what was below (effects may make it transparent).
        if el.blend == BlendMode::Normal && opacity >= 1.0 {
            self.gpu.draw_quad(mz_gpu::QuadDraw {
                texture: &out.texture,
                transform: [area.w as f32, 0.0, 0.0, area.h as f32, 0.0, 0.0],
                tint: [1.0; 4],
                blend: BlendState::Replace,
            });
        } else {
            self.composite(el.blend, &out.texture, area, opacity, main)?;
        }
        self.gpu.release_target(out);
        stats.layers_drawn += 1;
        Ok(())
    }

    /// Draws a finished layer onto the main target with a blend mode.
    fn composite(
        &mut self,
        blend: BlendMode,
        layer: &Texture,
        area: LayerArea,
        opacity: f32,
        main: &MainTarget<'_>,
    ) -> Result<(), RenderError> {
        let place = [
            area.w as f32,
            0.0,
            0.0,
            area.h as f32,
            area.x0 as f32,
            area.y0 as f32,
        ];
        let fixed = match blend {
            BlendMode::Normal => Some(BlendState::Over),
            BlendMode::Multiply => Some(BlendState::Multiply),
            BlendMode::Screen => Some(BlendState::Screen),
            BlendMode::LinearDodge => Some(BlendState::Add),
            BlendMode::Cutout => Some(BlendState::DestinationOut),
            _ => None,
        };
        if let Some(state) = fixed {
            self.gpu.draw_quad(mz_gpu::QuadDraw {
                texture: layer,
                transform: place,
                tint: [opacity; 4],
                blend: state,
            });
            return Ok(());
        }
        if let BlendMode::Mask | BlendMode::Intersect = blend {
            // These also clear everything outside the layer, so they cover the whole output;
            // the texture paint is transparent beyond the layer.
            let (ow, oh) = (main.size.0 as f32, main.size.1 as f32);
            let mesh = Mesh {
                positions: vec![0.0, 0.0, ow, 0.0, ow, oh, 0.0, oh],
                indices: vec![0, 1, 2, 0, 2, 3],
            };
            let (w, h) = (area.w as f32, area.h as f32);
            let uv = [
                1.0 / w,
                0.0,
                0.0,
                1.0 / h,
                -(area.x0 as f32) / w,
                -(area.y0 as f32) / h,
            ];
            self.gpu.draw_mesh_paint(
                &mesh.positions,
                &mesh.indices,
                [1.0, 0.0, 0.0, 1.0, 0.0, 0.0],
                MeshPaint::Texture {
                    texture: layer,
                    uv,
                    tint: [opacity; 4],
                },
                if blend == BlendMode::Mask {
                    BlendState::DestinationIn
                } else {
                    BlendState::SourceIn
                },
            );
            return Ok(());
        }
        let mode = shader_blend(blend);
        let surface = match (main.multisampled, self.msaa.as_ref(), main.target) {
            (true, Some(m), _) => mz_gpu::fx::Surface::Msaa(m),
            (_, _, Some(t)) => mz_gpu::fx::Surface::Target(t),
            _ => mz_gpu::fx::Surface::Window,
        };
        let back = self
            .gpu
            .copy_region(surface, main.size, (area.x0, area.y0, area.w, area.h))?;
        let out = self
            .gpu
            .blend_with_backdrop(layer, &back.texture, mode, opacity)?;
        self.bind_main(main);
        self.gpu.draw_quad(mz_gpu::QuadDraw {
            texture: &out.texture,
            transform: place,
            tint: [1.0; 4],
            blend: BlendState::Replace,
        });
        self.gpu.release_target(back);
        self.gpu.release_target(out);
        Ok(())
    }

    /// Runs `fx` over `layer` in order; returns the result (same size as the layer).
    #[allow(clippy::too_many_arguments)]
    fn apply_effects(
        &mut self,
        layer: RenderTarget,
        fx: &[ActiveEffect<'_>],
        seconds: f32,
        frame: &Frame<'_>,
        req: &RenderRequest<'_>,
        area: LayerArea,
        subject: Option<&Element>,
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<RenderTarget, RenderError> {
        use mz_effects::{Input, PassKind, TimeOp, Value};
        use mz_gpu::fx::Uniform;
        let (w, h) = (area.w, area.h);
        let mut current = layer;
        for f in fx {
            // Targets this effect makes: index 0 is its input; passes refer to others by index.
            let mut targets: Vec<Option<RenderTarget>> = vec![Some(current)];
            let mut prev = 0usize;
            let mut saved: Vec<(String, usize)> = Vec::new();
            // Layer parameters: the referenced elements rendered alone into this layer's area.
            let mut layer_params: Vec<(String, Option<RenderTarget>)> = Vec::new();
            for p in &f.def.params {
                if let Some(Value::Layer(id)) = f.values.get(&p.name) {
                    let t = match id {
                        Some(id) => self.render_alone(*id, req, frame, area, images, stats)?,
                        None => None,
                    };
                    layer_params.push((p.name.clone(), t));
                }
            }
            for (i, pass) in f.def.passes.iter().enumerate() {
                let input = match pass.input {
                    Input::Src => 0,
                    Input::Prev => prev,
                };
                let input_tex = targets[input].as_ref().unwrap().texture.clone();
                let out = match &pass.kind {
                    PassKind::Blur { blur } => {
                        let radius = match f.values.get(blur) {
                            Some(Value::Float(v)) => *v,
                            _ => blur.parse::<f32>().unwrap_or(0.0) * frame.k,
                        };
                        let b = self.gpu.blur(&input_tex, radius.max(0.0) / 2.0)?;
                        if (b.width(), b.height()) == (w, h) {
                            b
                        } else {
                            let full = self.gpu.resample(&b.texture, w, h)?;
                            self.gpu.release_target(b);
                            full
                        }
                    }
                    PassKind::Time { time } => {
                        let float = |n: &str| match f.values.get(n) {
                            Some(Value::Float(v)) => *v,
                            Some(Value::Int(v)) => *v as f32,
                            _ => 0.0,
                        };
                        match subject {
                            // Adjustment layers have no element of their own to re-render.
                            None => self.gpu.resample(&input_tex, w, h)?,
                            Some(sel) => {
                                let start = sel.span.start as f64;
                                // The element moves over time: place each copy with its
                                // transform at that time.
                                let place_at = |t: f64| {
                                    let w = crate::layout::world_matrices(req.scene, t);
                                    let m = w.get(&sel.id).map_or(Affine2::IDENTITY, |w| w.matrix);
                                    Affine2::translate(-(area.x0 as f32), -(area.y0 as f32))
                                        .then_after(frame.viewport.then_after(m))
                                };
                                let at = |t: f64| RenderRequest {
                                    document: req.document,
                                    scene: req.scene,
                                    time: t,
                                    output: req.output,
                                };
                                match time {
                                    TimeOp::Posterize => {
                                        let fps = float("fps").max(0.1) as f64;
                                        let local = (req.time - start).max(0.0) / 1000.0;
                                        let t = start + (local * fps).floor() / fps * 1000.0;
                                        self.render_layer(w, h, |r| {
                                            r.draw_element(
                                                sel,
                                                &at(t),
                                                place_at(t),
                                                1.0,
                                                Pass::All,
                                                images,
                                                stats,
                                            )
                                        })?
                                    }
                                    TimeOp::Echo => {
                                        let count = float("count").max(0.0) as usize;
                                        let (delay, decay) = (float("delay"), float("decay"));
                                        let out = self.gpu.acquire_target(w, h, Format::Rgba8)?;
                                        self.gpu.bind_target(Some(&out), (w, h));
                                        self.gpu.clear([0.0; 4]);
                                        // Oldest first, so the present frame lands on top.
                                        for i in (0..=count).rev() {
                                            let t = req.time - i as f64 * delay as f64;
                                            if t < start {
                                                continue;
                                            }
                                            let copy = self.render_layer(w, h, |r| {
                                                r.draw_element(
                                                    sel,
                                                    &at(t),
                                                    place_at(t),
                                                    1.0,
                                                    Pass::All,
                                                    images,
                                                    stats,
                                                )
                                            })?;
                                            let a = decay.powi(i as i32);
                                            self.gpu.bind_target(Some(&out), (w, h));
                                            self.gpu.draw_quad(mz_gpu::QuadDraw {
                                                texture: &copy.texture,
                                                transform: [w as f32, 0.0, 0.0, h as f32, 0.0, 0.0],
                                                tint: [a; 4],
                                                blend: BlendState::Over,
                                            });
                                            self.gpu.release_target(copy);
                                        }
                                        out
                                    }
                                }
                            }
                        }
                    }
                    PassKind::Glsl { .. } => {
                        let fs = f.def.fragment_source(pass).expect("glsl pass");
                        let dst = self.gpu.acquire_target(w, h, Format::Rgba8)?;
                        let src_tex = targets[0].as_ref().unwrap().texture.clone();
                        let mut textures: Vec<(String, Texture)> = vec![
                            ("u_in".into(), input_tex.clone()),
                            ("u_src".into(), src_tex.clone()),
                        ];
                        for b in &pass.buffers {
                            if let Some((_, idx)) = saved.iter().find(|(n, _)| n == b) {
                                let t = targets[*idx].as_ref().unwrap().texture.clone();
                                textures.push((format!("u_buf_{b}"), t));
                            }
                        }
                        let mut uniforms: Vec<(String, Uniform)> = vec![
                            ("u_size".into(), Uniform::V2([w as f32, h as f32])),
                            (
                                "u_texel".into(),
                                Uniform::V2([1.0 / w as f32, 1.0 / h as f32]),
                            ),
                            ("u_time".into(), Uniform::F(seconds)),
                            ("u_lod".into(), Uniform::F(self.effect_lod.clamp(0.1, 1.0))),
                        ];
                        for (name, v) in &f.values {
                            let u = match *v {
                                Value::Float(x) => Uniform::F(x),
                                Value::Int(x) => Uniform::I(x),
                                Value::Bool(x) => Uniform::B(x),
                                Value::Vec2(x) => Uniform::V2(x),
                                Value::Vec4(x) => Uniform::V4(x),
                                Value::Layer(_) | Value::Lut(_) => continue,
                            };
                            uniforms.push((format!("p_{name}"), u));
                        }
                        for (name, v) in &f.values {
                            let Value::Lut(media) = v else {
                                continue;
                            };
                            let lut = match media {
                                Some(m) => self.lut_texture(*m, images)?,
                                None => None,
                            };
                            uniforms.push((format!("p_{name}_set"), Uniform::B(lut.is_some())));
                            let (tex, size) = lut.unwrap_or((src_tex.clone(), 2));
                            textures.push((format!("p_{name}"), tex));
                            uniforms.push((format!("p_{name}_size"), Uniform::F(size as f32)));
                        }
                        for (name, t) in &layer_params {
                            let tex = t.as_ref().map_or(src_tex.clone(), |t| t.texture.clone());
                            textures.push((format!("p_{name}"), tex));
                            uniforms.push((format!("p_{name}_set"), Uniform::B(t.is_some())));
                        }
                        let tex_refs: Vec<(&str, &Texture)> =
                            textures.iter().map(|(n, t)| (n.as_str(), t)).collect();
                        let uni_refs: Vec<(&str, Uniform)> =
                            uniforms.iter().map(|(n, u)| (n.as_str(), *u)).collect();
                        self.gpu.effect_pass(
                            &format!("fx:{}:{i}", f.def.id),
                            &fs,
                            &dst,
                            &tex_refs,
                            &uni_refs,
                        )?;
                        dst
                    }
                };
                targets.push(Some(out));
                prev = targets.len() - 1;
                if let Some(name) = &pass.save {
                    saved.push((name.clone(), prev));
                }
            }
            for (_, t) in layer_params {
                if let Some(t) = t {
                    self.gpu.release_target(t);
                }
            }
            // The last output carries on; everything else returns to the pool.
            current = targets[prev].take().unwrap();
            for t in targets.into_iter().flatten() {
                self.gpu.release_target(t);
            }
        }
        Ok(current)
    }

    /// The uploaded strip for a LUT media item (loaded once).
    fn lut_texture(
        &mut self,
        media: Id,
        images: &mut dyn ImageProvider,
    ) -> Result<Option<(Texture, u32)>, RenderError> {
        if let Some((t, n)) = self.luts.get(&media) {
            return Ok(Some((t.clone(), *n)));
        }
        let Some(lut) = images.lut(media) else {
            return Ok(None);
        };
        let (w, h, px) = lut.strip_rgba8();
        let tex = self.gpu.upload_rgba8(w, h, &px, true)?;
        self.luts.insert(media, (tex.clone(), lut.size));
        Ok(Some((tex, lut.size)))
    }

    /// Renders one top-level element alone into a layer covering `area` (layer parameters).
    fn render_alone(
        &mut self,
        id: Id,
        req: &RenderRequest<'_>,
        frame: &Frame<'_>,
        area: LayerArea,
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<Option<RenderTarget>, RenderError> {
        let Some(el) = req.scene.elements.iter().find(|e| e.id == id) else {
            return Ok(None);
        };
        let Some(w) = frame.world.get(&id) else {
            return Ok(None);
        };
        let m = Affine2::translate(-(area.x0 as f32), -(area.y0 as f32))
            .then_after(frame.viewport.then_after(w.matrix));
        let el = el.clone();
        let t = self.render_layer(area.w, area.h, |r| {
            r.draw_element(&el, req, m, 1.0, Pass::All, images, stats)
        })?;
        Ok(Some(t))
    }

    /// Renders `draw` into a fresh `w`×`h` layer (multisampled when the main pass is) and
    /// returns the resolved texture's target.
    fn render_layer(
        &mut self,
        w: u32,
        h: u32,
        draw: impl FnOnce(&mut Self) -> Result<(), RenderError>,
    ) -> Result<RenderTarget, RenderError> {
        let out = self.gpu.acquire_target(w, h, Format::Rgba8)?;
        let msaa = if self.msaa_samples >= 2 && self.gpu.caps().max_samples >= 2 {
            self.gpu.acquire_msaa_target(w, h, self.msaa_samples).ok()
        } else {
            None
        };
        match &msaa {
            Some(m) => self.gpu.bind_msaa(m),
            None => self.gpu.bind_target(Some(&out), (w, h)),
        }
        self.gpu.clear([0.0; 4]);
        let result = draw(self);
        if let Some(m) = msaa {
            self.gpu.resolve(&m, Some(&out));
            self.gpu.release_msaa_target(m);
        }
        match result {
            Ok(()) => Ok(out),
            Err(e) => {
                self.gpu.release_target(out);
                Err(e)
            }
        }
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
    #[allow(clippy::too_many_arguments)]
    fn draw_stroke(
        &mut self,
        path: &mz_vector::Path,
        st: &Stroke,
        width_scale: f32,
        ctx: EvalCtx,
        opacity: f32,
        m: Affine2,
        tolerance: f32,
    ) {
        let c = st.color.sample(ctx);
        let a = (c.a * opacity).clamp(0.0, 1.0);
        let width = st.width.sample(ctx) * width_scale;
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
        let ends = strokeops::line_ends(line, st.start, st.end, width / width_scale * st.end_scale);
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

/// Per-frame values layered elements need.
struct Frame<'a> {
    /// Scene px → output px.
    k: f32,
    viewport: Affine2,
    world: &'a HashMap<Id, crate::layout::WorldTransform>,
    /// For a clipping mask: the element whose alpha it is clipped to.
    clip_base: Option<Id>,
}

/// An effect instance resolved for this frame.
struct ActiveEffect<'a> {
    def: &'a mz_effects::EffectDef,
    values: std::collections::BTreeMap<String, mz_effects::Value>,
}

/// Where a layer sits in the output, and its size.
#[derive(Clone, Copy)]
struct LayerArea {
    x0: i32,
    y0: i32,
    w: u32,
    h: u32,
}

/// The target the frame composites into, so layered elements can rebind it.
struct MainTarget<'a> {
    target: Option<&'a RenderTarget>,
    size: (u32, u32),
    multisampled: bool,
}

/// Which parts of an element a draw call covers.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Pass {
    /// Fill and stroke (centre-aligned strokes).
    All,
    FillOnly,
    /// An inside or outside stroke, drawn at twice its width before masking.
    StrokeAligned,
    /// The fill's shape in opaque white (the mask for aligned strokes).
    Mask,
}

impl Pass {
    fn fills(self) -> bool {
        self != Pass::StrokeAligned
    }

    fn strokes(self) -> bool {
        matches!(self, Pass::All | Pass::StrokeAligned)
    }

    fn fill_override(self, fill: &Fill) -> &Fill {
        static WHITE: std::sync::OnceLock<Fill> = std::sync::OnceLock::new();
        if self == Pass::Mask {
            WHITE.get_or_init(|| Fill::solid(Color::WHITE))
        } else {
            fill
        }
    }
}

/// Whether an element needs an offscreen layer (decorations computed from its alpha).
fn needs_layer(el: &Element) -> bool {
    let d = &el.decorations;
    // Erasers cut the drawing's own strokes, never what lies below it.
    let erases = matches!(&el.content, Content::Drawing(dr)
        if dr.strokes.iter().any(|s| s.tool == BrushTool::Eraser));
    erases
        || el.clip_to_below
        || el.blend != BlendMode::Normal
        || el.effects.iter().any(|e| e.enabled)
        || d.shadow.is_some()
        || d.glow.is_some()
        || !d.borders.is_empty()
        || d.stroke
            .as_ref()
            .is_some_and(|s| s.align != StrokeAlign::Center)
}

struct ShadowFx {
    color: Color,
    offset: (f32, f32),
    sigma: f32,
    spread: f32,
}

struct GlowFx {
    color: Color,
    sigma: f32,
    intensity: f32,
}

/// Border bands in output pixels. Outside borders stack outwards from the edge and inside
/// borders inwards; centred ones straddle the edge. Softness feathers the edge away from the
/// shape (both edges for centred borders).
fn border_bands(borders: &[Border], ctx: EvalCtx, k: f32) -> Vec<(Color, mz_gpu::fx::BorderBand)> {
    let (mut outside, mut inside) = (0.0f32, 0.0f32);
    let mut out = Vec::new();
    for b in borders {
        let w = b.width.sample(ctx).max(0.0) * k;
        if w <= 0.0 {
            continue;
        }
        let soft = b.softness.sample(ctx).clamp(0.0, 1.0) * w;
        let band = match b.align {
            StrokeAlign::Outside => {
                let band = mz_gpu::fx::BorderBand {
                    band: (outside, outside + w),
                    feather: (1.0, soft.max(1.0)),
                };
                outside += w;
                band
            }
            StrokeAlign::Inside => {
                let band = mz_gpu::fx::BorderBand {
                    band: (-inside - w, -inside),
                    feather: (soft.max(1.0), 1.0),
                };
                inside += w;
                band
            }
            StrokeAlign::Center => mz_gpu::fx::BorderBand {
                band: (-w / 2.0, w / 2.0),
                feather: ((soft / 2.0).max(1.0), (soft / 2.0).max(1.0)),
            },
        };
        out.push((b.color.sample(ctx), band));
    }
    out
}

/// Output-pixel rectangle `(x, y, w, h)` covering `local` bounds under `m` plus `margin`,
/// limited to what can reach the output. Sizes round up to 32 px so pooled layers get reused
/// while an element animates.
fn layer_rect(
    local: [f32; 4],
    m: Affine2,
    margin: f32,
    output: (u32, u32),
) -> Option<(i32, i32, u32, u32)> {
    let corners = [
        (local[0], local[1]),
        (local[2], local[1]),
        (local[2], local[3]),
        (local[0], local[3]),
    ]
    .map(|(x, y)| m.apply(Vec2::new(x, y)));
    let min_x = corners.iter().map(|p| p.x).fold(f32::INFINITY, f32::min) - margin;
    let min_y = corners.iter().map(|p| p.y).fold(f32::INFINITY, f32::min) - margin;
    let max_x = corners
        .iter()
        .map(|p| p.x)
        .fold(f32::NEG_INFINITY, f32::max)
        + margin;
    let max_y = corners
        .iter()
        .map(|p| p.y)
        .fold(f32::NEG_INFINITY, f32::max)
        + margin;
    // Content further outside the output than the margin cannot affect visible pixels.
    let x0 = min_x.max(-margin).floor();
    let y0 = min_y.max(-margin).floor();
    let x1 = max_x.min(output.0 as f32 + margin).ceil();
    let y1 = max_y.min(output.1 as f32 + margin).ceil();
    if !(x1 > x0 && y1 > y0) {
        return None;
    }
    let round = |v: f32| ((v as u32).div_ceil(32) * 32).max(32);
    let (w, h) = (round(x1 - x0), round(y1 - y0));
    // Spread the rounding evenly so the layer stays centred on the element (effects with a
    // centre point rely on it).
    let pad_x = (w as f32 - (x1 - x0)) / 2.0;
    let pad_y = (h as f32 - (y1 - y0)) / 2.0;
    Some((
        (x0 - pad_x).floor() as i32,
        (y0 - pad_y).floor() as i32,
        w,
        h,
    ))
}

/// How opaque a marker stroke is relative to its colour.
const MARKER_ALPHA: f32 = 0.6;

/// Identifies a drawing's strokes at a tolerance (for the mesh cache).
fn drawing_key(d: &DrawingContent, tolerance: f32) -> u64 {
    use std::hash::{Hash, Hasher};
    let mut h = std::collections::hash_map::DefaultHasher::new();
    tolerance.to_bits().hash(&mut h);
    for s in &d.strokes {
        (s.tool as u8).hash(&mut h);
        s.width.to_bits().hash(&mut h);
        for p in &s.points {
            (p.x.to_bits(), p.y.to_bits(), p.pressure.to_bits()).hash(&mut h);
        }
    }
    h.finish()
}

/// GPU paint for a colour-glyph layer.
fn glyph_paint(p: &mz_text::GlyphPaint, opacity: f32) -> Paint {
    let pm = |c: &mz_text::Rgba| {
        let a = (c[3] * opacity).clamp(0.0, 1.0);
        [c[0] * a, c[1] * a, c[2] * a, a]
    };
    let stops = |s: &[(f32, mz_text::Rgba)]| -> Vec<(f32, [f32; 4])> {
        s.iter()
            .take(mz_gpu::MAX_GRADIENT_STOPS)
            .map(|(t, c)| (*t, pm(c)))
            .collect()
    };
    let grad =
        |shape, start: lyon_point::Point, end: lyon_point::Point, s: &[(f32, mz_text::Rgba)]| {
            Paint::Gradient(GradientPaint {
                shape,
                start: [start.x, start.y],
                end: [end.x, end.y],
                stops: stops(s),
            })
        };
    match p {
        mz_text::GlyphPaint::Solid(c) => Paint::Solid(pm(c)),
        mz_text::GlyphPaint::Linear { start, end, stops } => {
            grad(GradientShape::Linear, *start, *end, stops)
        }
        mz_text::GlyphPaint::Radial {
            center,
            radius,
            stops,
        } => grad(
            GradientShape::Radial,
            *center,
            lyon_point::point(center.x + radius, center.y),
            stops,
        ),
        mz_text::GlyphPaint::Sweep {
            center,
            toward,
            stops,
        } => grad(GradientShape::Sweep, *center, *toward, stops),
    }
}

/// The shader for blend modes the fixed-function blender cannot do.
fn shader_blend(b: BlendMode) -> mz_gpu::fx::ShaderBlend {
    use mz_gpu::fx::ShaderBlend as S;
    match b {
        BlendMode::ColorBurn => S::ColorBurn,
        BlendMode::LinearBurn => S::LinearBurn,
        BlendMode::DarkerColor => S::DarkerColor,
        BlendMode::ColorDodge => S::ColorDodge,
        BlendMode::LighterColor => S::LighterColor,
        BlendMode::Overlay => S::Overlay,
        BlendMode::SoftLight => S::SoftLight,
        BlendMode::HardLight => S::HardLight,
        BlendMode::VividLight => S::VividLight,
        BlendMode::LinearLight => S::LinearLight,
        BlendMode::PinLight => S::PinLight,
        BlendMode::HardMix => S::HardMix,
        BlendMode::Difference => S::Difference,
        BlendMode::Exclusion => S::Exclusion,
        BlendMode::Subtract => S::Subtract,
        BlendMode::Divide => S::Divide,
        BlendMode::Hue => S::Hue,
        BlendMode::Saturation => S::Saturation,
        BlendMode::Color => S::Color,
        // The fixed-function MIN/MAX equations would also compare alpha, turning the backdrop
        // around the layer transparent.
        BlendMode::Darken => S::Darken,
        BlendMode::Lighten => S::Lighten,
        // Luminosity, and the fixed-function modes never reach here.
        _ => S::Luminosity,
    }
}

fn premul(c: Color, opacity: f32) -> [f32; 4] {
    let a = (c.a * opacity).clamp(0.0, 1.0);
    [c.r * a, c.g * a, c.b * a, a]
}

fn text_params(t: &TextContent, ctx: EvalCtx) -> mz_text::TextParams {
    mz_text::TextParams {
        size: t.style.size.sample(ctx).max(0.5),
        weight: t.style.font.weight,
        align: t.style.align,
        wrap_width: t.style.wrap_width,
        letter_spacing: t.style.letter_spacing.sample(ctx),
        line_spacing: t.style.line_spacing.sample(ctx),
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
