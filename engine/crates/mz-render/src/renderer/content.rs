//! Drawing element content: fills, strokes, text, drawings and media, and the paints they use.

use super::*;

impl Renderer {
    /// Draws one element's content with transform `m`. `Pass` picks fill, stroke or both.
    #[allow(clippy::too_many_arguments)]
    pub(super) fn draw_element(
        &mut self,
        el: &Element,
        req: &RenderRequest<'_>,
        m: Affine2,
        opacity: f32,
        pass: Pass,
        main: &MainTarget<'_>,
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
            Content::Group(g) if pass.fills() => {
                let Some(t) = g.time_at(el.span, req.time) else {
                    return Ok(());
                };
                let ns = &g.scene;
                let (w, h) = (ns.width as f32, ns.height as f32);
                let nested = RenderRequest {
                    document: req.document,
                    scene: ns,
                    time: t,
                    output: req.output,
                };
                // The nested scene's canvas is centred on the element origin.
                let to_scene = m.then_after(Affine2::translate(-w / 2.0, -h / 2.0));
                if g.precompose == Precompose::Fixed {
                    // At the nested scene's own resolution, then transformed like an image.
                    let (pw, ph) = (ns.width.max(1), ns.height.max(1));
                    let image = self.render_layer(pw, ph, |r, lm| {
                        r.draw_scene(
                            &nested,
                            Affine2::IDENTITY,
                            1.0,
                            g.show_background,
                            lm,
                            images,
                            stats,
                        )
                    })?;
                    self.bind_main(main);
                    self.gpu.draw_quad(mz_gpu::QuadDraw {
                        texture: &image.texture,
                        transform: affine6(to_scene.then_after(Affine2::scale(w, h))),
                        tint: [opacity; 4],
                        blend: BlendState::Over,
                    });
                    self.gpu.release_target(image);
                } else {
                    self.draw_scene(
                        &nested,
                        to_scene,
                        opacity,
                        g.show_background,
                        main,
                        images,
                        stats,
                    )?;
                    self.bind_main(main);
                }
                stats.layers_drawn += 1;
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
    pub(super) fn local_bounds(&self, el: &Element, ctx: EvalCtx) -> Option<[f32; 4]> {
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
            Content::Group(g) => {
                let (w, h) = (g.scene.width as f32, g.scene.height as f32);
                [-w / 2.0, -h / 2.0, w / 2.0, h / 2.0]
            }
            _ => return None,
        };
        let pad = el.decorations.stroke.as_ref().map_or(0.0, |st| {
            // Miter joins reach up to half the miter limit times the width; line ends scale too.
            st.width.sample(ctx).abs() * (2.0 + st.end_scale)
        });
        Some([base[0] - pad, base[1] - pad, base[2] + pad, base[3] + pad])
    }

    /// Turns a fill into GPU paint for a mesh whose local bounds are `bounds`
    /// (`[min_x, min_y, max_x, max_y]`). `None` when nothing should be drawn.
    #[allow(clippy::too_many_arguments)]
    pub(super) fn resolve_fill(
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
    pub(super) fn draw_stroke(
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

    pub(super) fn draw_paint(&mut self, mesh: &Mesh, m: Affine2, paint: &Paint) {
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
}

/// A fill resolved for one frame.
pub(super) enum Paint {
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
pub(super) fn fit_uv(bounds: [f32; 4], tex: Vec2, fit: Fit) -> [f32; 6] {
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
pub(super) fn gradient_paint(
    g: &Gradient,
    ctx: EvalCtx,
    opacity: f32,
    bounds: [f32; 4],
) -> GradientPaint {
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

/// Which parts of an element a draw call covers.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum Pass {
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

/// How opaque a marker stroke is relative to its colour.
pub(super) const MARKER_ALPHA: f32 = 0.6;

/// Identifies a drawing's strokes at a tolerance (for the mesh cache).
pub(super) fn drawing_key(d: &DrawingContent, tolerance: f32) -> u64 {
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
pub(super) fn glyph_paint(p: &mz_text::GlyphPaint, opacity: f32) -> Paint {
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

pub(super) fn premul(c: Color, opacity: f32) -> [f32; 4] {
    let a = (c.a * opacity).clamp(0.0, 1.0);
    [c.r * a, c.g * a, c.b * a, a]
}

pub(super) fn text_params(t: &TextContent, ctx: EvalCtx) -> mz_text::TextParams {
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
