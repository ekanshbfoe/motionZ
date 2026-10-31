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
        // Gold's element effects (text spacing, stroke overrides) change what is drawn.
        let prepared = crate::native::prepare(el, ctx, req.scene);
        let el = prepared.as_ref().unwrap_or(el);
        // Gold's Grow Parts and Shake Parts: letters and strokes move on their own; any other
        // layer is one part.
        let parts = crate::native::parts::PartsFx::of(el, ctx);
        let m = match (&parts, &el.content) {
            (Some(p), c) if !matches!(c, Content::Text(_) | Content::Drawing(_)) => {
                let c = self.local_bounds(el, ctx).map_or(Vec2::ZERO, |b| {
                    Vec2::new((b[0] + b[2]) / 2.0, (b[1] + b[3]) / 2.0)
                });
                m.then_after(p.part(0, 1, c))
            }
            _ => m,
        };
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
                let tolerance = 0.2 / screen_scale;
                let gold = crate::native::text::TextFx::of(el, ctx);
                if !t.animators.is_empty() || gold.is_some() || parts.is_some() {
                    let text = AnimatedText {
                        el,
                        t,
                        layout: &layout,
                        foreground,
                        stroke,
                        stroke_scale,
                        tolerance,
                        gold,
                        parts,
                    };
                    return self.draw_animated_text(&text, req, m, opacity, pass, images, stats);
                }
                let path = geometry.mono;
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
                    // At the nested scene's own resolution, then transformed like an image. The
                    // image depends only on the scene and its time, so a paused preview or a
                    // looping group reuses it; scenes with media are redrawn (frames arrive
                    // asynchronously).
                    // Scaled down to fit a texture when the nested scene is larger than this GPU
                    // allows; the image is stretched back to the scene's size below.
                    let max = self.gpu.caps().max_texture_size.max(1);
                    let fit = (max as f32 / ns.width.max(ns.height).max(1) as f32).min(1.0);
                    let (pw, ph) = (
                        ((ns.width.max(1) as f32 * fit) as u32).clamp(1, max),
                        ((ns.height.max(1) as f32 * fit) as u32).clamp(1, max),
                    );
                    let key = (
                        std::sync::Arc::as_ptr(&g.scene) as usize,
                        (t * 1000.0).round() as i64,
                        g.show_background,
                    );
                    let cacheable = !has_media(ns);
                    let image = match self.groups.remove(&el.id) {
                        Some(c) if cacheable && c.key == key => c.image,
                        old => {
                            if let Some(c) = old {
                                self.gpu.release_target(c.image);
                            }
                            self.render_layer(pw, ph, |r, lm| {
                                r.draw_scene(
                                    &nested,
                                    Affine2::scale(fit, fit),
                                    1.0,
                                    g.show_background,
                                    lm,
                                    images,
                                    stats,
                                )
                            })?
                        }
                    };
                    self.bind_main(main);
                    self.gpu.draw_quad(mz_gpu::QuadDraw {
                        texture: &image.texture,
                        transform: affine6(to_scene.then_after(Affine2::scale(w, h))),
                        tint: [opacity; 4],
                        blend: BlendState::Over,
                    });
                    if cacheable {
                        self.groups.insert(
                            el.id,
                            GroupImage {
                                key,
                                image,
                                used: true,
                            },
                        );
                    } else {
                        self.gpu.release_target(image);
                    }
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
                // Gold's Drawing Progress and Stroke Taper cut and shape the strokes.
                let fx = crate::native::drawing::DrawingFx::of(el, ctx);
                let key = {
                    use std::hash::{Hash, Hasher};
                    let mut h = std::collections::hash_map::DefaultHasher::new();
                    drawing_key(d, tolerance).hash(&mut h);
                    fx.map(|f| f.key()).hash(&mut h);
                    h.finish()
                };
                if self.drawings.get(&el.id).is_none_or(|(k, _)| *k != key) {
                    let ranges = fx.map(|f| f.ranges(d));
                    let meshes = d
                        .strokes
                        .iter()
                        .enumerate()
                        .map(|(i, st)| {
                            let path = match (&fx, &ranges) {
                                (Some(f), Some(r)) => {
                                    mz_vector::brush::brush_path_with(st, tolerance, r[i], &|u| {
                                        f.width(u)
                                    })
                                }
                                _ => mz_vector::brush::brush_path(st, tolerance),
                            };
                            mz_vector::fill(&path, false, tolerance)
                        })
                        .collect();
                    self.drawings.insert(el.id, (key, meshes));
                }
                let (_, meshes) = &self.drawings[&el.id];
                let count = d.strokes.len();
                for (i, (st, mesh)) in d.strokes.iter().zip(meshes).enumerate() {
                    let m = match &parts {
                        Some(p) => {
                            let c = mesh.bounds().map_or(Vec2::ZERO, |b| {
                                Vec2::new((b[0] + b[2]) / 2.0, (b[1] + b[3]) / 2.0)
                            });
                            m.then_after(p.part(i, count, c))
                        }
                        None => m,
                    };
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
        local_bounds(&self.fonts, el, ctx)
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
                // Decoders hand out frames as stored; phones record portrait video as landscape
                // frames plus a rotation to show them with.
                let rotation = video.map_or(0, |m| m.rotation);
                let tex = if let Some(item) = video {
                    let mt = timing.media_time(el.span, item.duration_ms, req.time);
                    images.video_frame(&mut self.gpu, *media, mt)
                } else {
                    if !self.images.contains_key(media) && !self.failed_images.contains(media) {
                        if let Some((iw, ih, px)) = images.image(*media) {
                            // A failed upload (too large for this GPU) is not retried: decoding
                            // and resizing a big photo again every frame stalls the preview.
                            let tex =
                                self.gpu.upload_rgba8(iw, ih, &px, false).inspect_err(|_| {
                                    self.failed_images.insert(*media);
                                })?;
                            self.images.insert(*media, tex);
                            stats.textures_uploaded += 1;
                        }
                    }
                    self.images.get(media).cloned()
                };
                tex.map(|texture| {
                    let (w, h) = (texture.width as f32, texture.height as f32);
                    let shown = if rotation % 180 == 90 {
                        Vec2::new(h, w)
                    } else {
                        Vec2::new(w, h)
                    };
                    let uv = rotate_uv(fit_uv(bounds, shown, *fit), rotation);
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

    /// Text with animators: each glyph drawn on its own with the combined animator change
    /// (offset, scale and rotation around the glyph's centre, opacity, fill, tracking), and
    /// Gold's text transform per contour, letter, word or line on top.
    #[allow(clippy::too_many_arguments)]
    fn draw_animated_text(
        &mut self,
        a: &AnimatedText<'_>,
        req: &RenderRequest<'_>,
        m: Affine2,
        opacity: f32,
        pass: Pass,
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<(), RenderError> {
        use crate::native::text::Component;
        use mz_model::text_animator::{glyph_change, UnitIndex};
        let (el, t, layout) = (a.el, a.t, a.layout);
        let ctx = el.ctx_at(req.time);
        let (w, h) = (layout.width, layout.height);
        let glyphs = mz_text::glyph_geometries(
            &self.fonts,
            layout,
            t.style.font.weight,
            a.foreground,
            -w / 2.0,
            -h / 2.0,
        );
        // Unit indices: words end at whitespace, lines follow the layout.
        let is_space = |cluster: u32| {
            t.text[cluster as usize..]
                .chars()
                .next()
                .is_some_and(char::is_whitespace)
        };
        let mut line_of = Vec::with_capacity(glyphs.len());
        for (li, line) in layout.lines.iter().enumerate() {
            line_of.extend(std::iter::repeat_n(li, line.glyphs.len()));
        }
        let mut word_of = Vec::with_capacity(glyphs.len());
        let mut word = 0usize;
        let mut prev_space = true;
        for (g, _) in &glyphs {
            let space = is_space(g.cluster);
            if !space && prev_space && !word_of.is_empty() {
                word += 1;
            }
            word_of.push(word);
            prev_space = space;
        }
        let words = word + 1;
        let bounds = [-w / 2.0, -h / 2.0, w / 2.0, h / 2.0];
        let size = layout.size;
        // Each glyph's pieces: the whole glyph, or its contours for Gold's Contour component.
        let contours = a
            .gold
            .as_ref()
            .is_some_and(|g| g.component == Component::Contour);
        let pieces: Vec<Vec<mz_vector::Path>> = glyphs
            .iter()
            .map(|(_, geom)| {
                if contours {
                    strokeops::split_contours(&geom.mono)
                } else {
                    vec![geom.mono.clone()]
                }
            })
            .collect();
        // Gold's units: which unit each piece belongs to, and each unit's centre.
        let mut letter = 0usize;
        let mut contour = 0usize;
        let unit_of: Vec<Vec<usize>> = glyphs
            .iter()
            .enumerate()
            .map(|(i, (g, _))| match a.gold.as_ref().map(|g| g.component) {
                Some(Component::Whole) | None => vec![0; pieces[i].len()],
                Some(Component::Contour) => (0..pieces[i].len())
                    .map(|_| {
                        contour += 1;
                        contour - 1
                    })
                    .collect(),
                Some(Component::Letter) => {
                    let at = letter;
                    if !is_space(g.cluster) {
                        letter += 1;
                    }
                    vec![at; pieces[i].len()]
                }
                Some(Component::Word) => vec![word_of[i]; pieces[i].len()],
                Some(Component::Line) => {
                    vec![line_of.get(i).copied().unwrap_or(0); pieces[i].len()]
                }
            })
            .collect();
        let units = unit_of.iter().flatten().max().map_or(0, |u| u + 1);
        let mut unit_bounds: Vec<Option<[f32; 4]>> = vec![None; units];
        for (ps, us) in pieces.iter().zip(&unit_of) {
            for (p, &u) in ps.iter().zip(us) {
                if let Some(b) = mz_vector::path_bounds(p) {
                    let ub = unit_bounds[u].get_or_insert(b);
                    *ub = [
                        ub[0].min(b[0]),
                        ub[1].min(b[1]),
                        ub[2].max(b[2]),
                        ub[3].max(b[3]),
                    ];
                }
            }
        }
        let gold_pieces: Vec<crate::native::text::Piece> = match &a.gold {
            Some(g) => {
                // Letters count only what is drawn; spaces share the next letter's amount.
                let n = match g.component {
                    Component::Letter => letter.max(1),
                    _ => units,
                };
                let amounts = g.amounts(n);
                (0..units)
                    .map(|u| {
                        let c = unit_bounds[u].map_or(Vec2::ZERO, |b| {
                            Vec2::new((b[0] + b[2]) / 2.0, (b[1] + b[3]) / 2.0)
                        });
                        g.piece(amounts.get(u).copied().unwrap_or(0.0), c)
                    })
                    .collect()
            }
            None => Vec::new(),
        };
        // Grow and Shake Parts: each drawn letter is a part.
        let letters = glyphs.iter().filter(|(g, _)| !is_space(g.cluster)).count();
        let mut part_at = 0usize;
        let mut extra = 0.0f32;
        let mut last_line = usize::MAX;
        for (i, (g, geom)) in glyphs.iter().enumerate() {
            let part = a.parts.map(|p| {
                let c = mz_vector::path_bounds(&geom.mono).map_or(Vec2::ZERO, |b| {
                    Vec2::new((b[0] + b[2]) / 2.0, (b[1] + b[3]) / 2.0)
                });
                p.part(part_at, letters, c)
            });
            if !is_space(g.cluster) {
                part_at += 1;
            }
            let m = part.map_or(m, |p| m.then_after(p));
            if line_of.get(i).copied() != Some(last_line) {
                extra = 0.0;
                last_line = line_of.get(i).copied().unwrap_or(0);
            }
            let ch = glyph_change(
                &t.animators,
                UnitIndex {
                    char: i,
                    chars: glyphs.len(),
                    word: word_of[i],
                    words,
                    line: line_of.get(i).copied().unwrap_or(0),
                    lines: layout.lines.len(),
                },
                ctx,
            );
            let shift = extra;
            extra += ch.tracking * size;
            // Transform around the glyph's centre.
            let c = mz_vector::path_bounds(&geom.mono)
                .or_else(|| {
                    geom.color
                        .first()
                        .and_then(|l| mz_vector::path_bounds(&l.path))
                })
                .map(|b| Vec2::new((b[0] + b[2]) / 2.0, (b[1] + b[3]) / 2.0))
                .unwrap_or(Vec2::new(
                    g.x - w / 2.0 + size * 0.3,
                    g.y - h / 2.0 - size * 0.35,
                ));
            let animated = Affine2::translate(c.x + ch.offset.x + shift, c.y + ch.offset.y)
                .then_after(Affine2::rotate_deg(ch.rotation))
                .then_after(Affine2::scale(ch.scale, ch.scale))
                .then_after(Affine2::translate(-c.x, -c.y));
            for (k, path) in pieces[i].iter().enumerate() {
                let gp = gold_pieces.get(unit_of[i][k]);
                let o = opacity * ch.opacity * gp.map_or(1.0, |p| p.opacity);
                if o <= 0.0 {
                    continue;
                }
                let gm = m
                    .then_after(gp.map_or(Affine2::IDENTITY, |p| p.m))
                    .then_after(animated);
                if let Some(st) = a.stroke {
                    self.draw_stroke(path, st, a.stroke_scale, ctx, o, gm, a.tolerance);
                }
                if !pass.fills() {
                    continue;
                }
                let base = pass.fill_override(&t.fill);
                let mixed;
                let fill = match base {
                    Fill::Solid { color } if pass != Pass::Mask => {
                        let mut col: Color = color.sample(ctx);
                        let mix = <Color as mz_model::Interpolate>::interpolate;
                        if let Some((to, k)) = ch.fill {
                            col = mix(&col, &to, k);
                        }
                        if let Some((to, k)) = gp.and_then(|p| p.fill) {
                            col = mix(&col, &to, k);
                        }
                        mixed = Fill::solid(col);
                        &mixed
                    }
                    _ => base,
                };
                if let Some(paint) = self.resolve_fill(fill, el, req, o, bounds, images, stats)? {
                    let mesh = mz_vector::fill(path, false, a.tolerance);
                    self.draw_paint(&mesh, gm, &paint);
                }
                // Colour glyphs (emoji) go with the glyph's first piece.
                if k > 0 {
                    continue;
                }
                for layer in &geom.color {
                    let mesh = mz_vector::fill(&layer.path, false, a.tolerance);
                    let paint = if pass == Pass::Mask {
                        Paint::Solid([1.0; 4])
                    } else {
                        glyph_paint(&layer.paint, o)
                    };
                    self.draw_paint(&mesh, gm, &paint);
                }
            }
            // A glyph with no outline still carries its colour layers.
            if pieces[i].is_empty() && pass.fills() {
                let o = opacity * ch.opacity;
                let gm = m.then_after(animated);
                for layer in &geom.color {
                    let mesh = mz_vector::fill(&layer.path, false, a.tolerance);
                    let paint = if pass == Pass::Mask {
                        Paint::Solid([1.0; 4])
                    } else {
                        glyph_paint(&layer.paint, o)
                    };
                    self.draw_paint(&mesh, gm, &paint);
                }
            }
        }
        stats.layers_drawn += 1;
        Ok(())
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

/// Turns texture coordinates of the picture as shown into coordinates of the stored frame,
/// for a picture shown rotated `degrees` clockwise (0, 90, 180 or 270).
pub(super) fn rotate_uv(uv: [f32; 6], degrees: u16) -> [f32; 6] {
    // (u, v) of the stored frame from (s, t) of the shown picture.
    let [a, b, c, d, e, f] = uv;
    match degrees % 360 {
        90 => [b, -a, d, -c, f, 1.0 - e],
        180 => [-a, -b, -c, -d, 1.0 - e, 1.0 - f],
        270 => [-b, a, -d, c, 1.0 - f, e],
        _ => uv,
    }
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

/// A fixed-size group's rendered image, reused while its scene (by identity: edits replace
/// the `Arc`) and time stay the same.
pub(super) struct GroupImage {
    pub(super) key: (usize, i64, bool),
    pub(super) image: RenderTarget,
    pub(super) used: bool,
}

/// Whether a scene (or any group in it) shows video or images.
fn has_media(scene: &Scene) -> bool {
    scene.elements.iter().any(|e| match &e.content {
        Content::Media(_) => true,
        Content::Group(g) => has_media(&g.scene),
        Content::Shape(s) => matches!(s.fill, Fill::Media { .. }),
        Content::Text(t) => matches!(t.fill, Fill::Media { .. }),
        _ => false,
    })
}

/// Text with animators, resolved for one draw.
pub(super) struct AnimatedText<'a> {
    pub(super) el: &'a Element,
    pub(super) t: &'a TextContent,
    pub(super) layout: &'a mz_text::Layout,
    pub(super) foreground: [f32; 4],
    pub(super) stroke: Option<&'a Stroke>,
    pub(super) stroke_scale: f32,
    pub(super) tolerance: f32,
    /// Gold's Text Transform or GM Text Animator.
    pub(super) gold: Option<crate::native::text::TextFx>,
    /// Gold's Grow Parts and Shake Parts, per letter.
    pub(super) parts: Option<crate::native::parts::PartsFx>,
}

#[cfg(test)]
mod tests {
    use super::*;

    fn apply(uv: [f32; 6], x: f32, y: f32) -> (f32, f32) {
        (uv[0] * x + uv[2] * y + uv[4], uv[1] * x + uv[3] * y + uv[5])
    }

    #[test]
    fn rotated_video_maps_its_corners() {
        // A frame stored landscape and shown rotated 90° clockwise in a portrait box.
        let b = [0.0, 0.0, 10.0, 20.0];
        let uv = fit_uv(b, Vec2::new(10.0, 20.0), Fit::Stretch);
        let r = |deg| rotate_uv(uv, deg);
        let close = |(u, v): (f32, f32), want: (f32, f32)| {
            assert!(
                (u - want.0).abs() < 1e-5 && (v - want.1).abs() < 1e-5,
                "{u},{v}"
            )
        };
        // The stored frame's top-left shows at the top-right after 90°, bottom-right after
        // 180°, bottom-left after 270°.
        close(apply(r(90), 10.0, 0.0), (0.0, 0.0));
        close(apply(r(180), 10.0, 20.0), (0.0, 0.0));
        close(apply(r(270), 0.0, 20.0), (0.0, 0.0));
        // And its top-right shows at the bottom-right after 90°.
        close(apply(r(90), 10.0, 20.0), (1.0, 0.0));
        assert_eq!(r(0), uv);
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

/// Element-local bounds of everything `el` draws (fill, stroke and line ends), or `None` when it
/// draws nothing.
pub fn local_bounds(fonts: &mz_text::FontStore, el: &Element, ctx: EvalCtx) -> Option<[f32; 4]> {
    let base = match &el.content {
        Content::Text(t) => {
            let face = fonts.resolve(&t.style.font)?;
            let l = mz_text::layout(fonts, face, &t.text, text_params(t, ctx));
            [
                -l.width / 2.0,
                -l.height / 2.0,
                l.width / 2.0,
                l.height / 2.0,
            ]
        }
        Content::Shape(s) => mz_vector::path_bounds(&mz_vector::geometry_path(&s.geometry, ctx).0)?,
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

/// The four corners (scene pixels, clockwise from top-left) of a top-level element's bounds at
/// time `t`, for a selection frame on the canvas. `None` for elements that draw nothing.
pub fn element_outline(
    fonts: &mz_text::FontStore,
    scene: &mz_model::Scene,
    id: mz_model::Id,
    t: f64,
) -> Option<[mz_model::Vec2; 4]> {
    let el = scene.get(id)?;
    let b = local_bounds(fonts, el, el.ctx_at(t))?;
    let m = crate::world_matrices(scene, t).get(&id)?.matrix;
    Some(
        [[b[0], b[1]], [b[2], b[1]], [b[2], b[3]], [b[0], b[3]]]
            .map(|[x, y]| m.apply(mz_model::Vec2::new(x, y))),
    )
}

/// The reshaping dots of a top-level parametric shape at time `t`: each handle (element-local)
/// with the element's local → scene matrix. `None` for anything else.
pub fn shape_handles(
    scene: &mz_model::Scene,
    id: mz_model::Id,
    t: f64,
) -> Option<(Vec<mz_vector::handles::Handle>, mz_model::Affine2)> {
    let el = scene.get(id)?;
    let Content::Shape(s) = &el.content else {
        return None;
    };
    let mz_model::content::Geometry::Parametric { shape, params } = &s.geometry else {
        return None;
    };
    let def = mz_vector::shapes::get(shape)?;
    let (values, w, h) = mz_vector::geometry::parametric_values(params, el.ctx_at(t));
    let m = crate::world_matrices(scene, t).get(&id)?.matrix;
    Some((def.handles(w, h, &values), m))
}

#[cfg(test)]
mod outline_tests {
    use super::*;
    use mz_model::content::{Geometry, ShapeContent};
    use mz_model::{Track, Vec2, Vec3};
    use mz_time::Lifespan;

    #[test]
    fn outlines_follow_the_transform() {
        let mut scene = mz_model::Scene::new(1000, 1000, mz_time::FrameRate::FPS_30, 1000);
        let mut el = Element::new(
            "box",
            Lifespan::new(0, 1000),
            Content::Shape(ShapeContent {
                geometry: Geometry::Rect {
                    size: Track::fixed(Vec2::new(200.0, 100.0)),
                    radius: Track::fixed(0.0),
                },
                fill: mz_model::paint::Fill::solid(mz_model::Color::WHITE),
            }),
        );
        el.transform.position = Track::fixed(Vec3::new(500.0, 400.0, 0.0));
        el.transform.rotation = Track::fixed(90.0);
        let id = el.id;
        scene.elements.push(std::sync::Arc::new(el));
        let fonts = mz_text::FontStore::with_bundled();
        let q = element_outline(&fonts, &scene, id, 0.0).unwrap();
        // 200×100 turned a quarter: 100 wide, 200 tall around (500, 400).
        let xs: Vec<f32> = q.iter().map(|p| p.x.round()).collect();
        let ys: Vec<f32> = q.iter().map(|p| p.y.round()).collect();
        assert_eq!(xs.iter().cloned().fold(f32::MAX, f32::min), 450.0);
        assert_eq!(xs.iter().cloned().fold(f32::MIN, f32::max), 550.0);
        assert_eq!(ys.iter().cloned().fold(f32::MAX, f32::min), 300.0);
        assert_eq!(ys.iter().cloned().fold(f32::MIN, f32::max), 500.0);
        assert!(element_outline(&fonts, &scene, mz_model::Id::new(), 0.0).is_none());
    }

    #[test]
    fn shape_handles_come_with_the_layer_matrix() {
        let mut scene = mz_model::Scene::new(1000, 1000, mz_time::FrameRate::FPS_30, 1000);
        let mut params = std::collections::BTreeMap::new();
        params.insert(
            "size".to_owned(),
            mz_model::effect::Param::Vec2(Track::fixed(Vec2::new(100.0, 100.0))),
        );
        let mut el = Element::new(
            "star",
            Lifespan::new(0, 1000),
            Content::Shape(ShapeContent {
                geometry: Geometry::Parametric {
                    shape: "star".into(),
                    params,
                },
                fill: mz_model::paint::Fill::solid(mz_model::Color::WHITE),
            }),
        );
        el.transform.position = Track::fixed(Vec3::new(500.0, 400.0, 0.0));
        let id = el.id;
        scene.elements.push(std::sync::Arc::new(el));
        let (hs, m) = shape_handles(&scene, id, 0.0).unwrap();
        assert_eq!(hs[0].param, "inner");
        let at = m.apply(Vec2::new(hs[0].pos.x, hs[0].pos.y));
        // The inner corner sits up and to the right of the centre.
        assert!(at.x > 500.0 && at.y < 400.0, "{at:?}");
    }
}
