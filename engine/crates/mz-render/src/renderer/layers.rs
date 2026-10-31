//! Offscreen layers: decorations, clipping, adjustment layers and compositing with blend modes.

use super::*;

impl Renderer {
    /// Draws an element through an offscreen layer: its shadow, glow, the element itself and
    /// its borders, in that order, all computed from the layer's alpha.
    #[allow(clippy::too_many_arguments)]
    pub(super) fn draw_layered(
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
                    groups: mz_effects::am::groups(e),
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
        // So do Gold effects: AM shaders work in screen space (ADR-0024).
        let timed = fx.iter().any(|f| {
            f.def.am.is_some()
                || f.def
                    .passes
                    .iter()
                    .any(|p| matches!(p.kind, mz_effects::PassKind::Time { .. }))
        });
        let margin = margin.min(max_margin(self.gpu.caps().max_texture_size, main.size));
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
        let layer = self.render_layer(lw, lh, |r, lm| {
            let pass = if aligned { Pass::FillOnly } else { Pass::All };
            r.draw_element(el, req, to_layer, 1.0, pass, lm, images, stats)
        })?;
        if aligned {
            let st = d.stroke.as_ref().unwrap();
            let stroke = self.render_layer(lw, lh, |r, lm| {
                r.draw_element(
                    el,
                    req,
                    to_layer,
                    1.0,
                    Pass::StrokeAligned,
                    lm,
                    images,
                    stats,
                )
            })?;
            let mask = self.render_layer(lw, lh, |r, lm| {
                r.draw_element(el, req, to_layer, 1.0, Pass::Mask, lm, images, stats)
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
            // Where the layer was a frame ago, for the velocity uniforms.
            let fps = req.scene.frame_rate.as_f64().max(1.0);
            let prev = if fx.iter().any(|f| f.def.am.is_some()) {
                crate::layout::world_matrices(req.scene, req.time - 1000.0 / fps)
                    .get(&el.id)
                    .map_or(to_layer, |w| {
                        Affine2::translate(-(x0 as f32), -(y0 as f32))
                            .then_after(frame.viewport)
                            .then_after(w.matrix)
                    })
            } else {
                to_layer
            };
            let am_layer = AmLayer::new(
                local,
                to_layer,
                prev,
                k,
                (el.span.start as f32 / 1000.0, el.span.end as f32 / 1000.0),
            );
            let wants_backdrop = fx.iter().any(|f| {
                f.def.am.as_ref().is_some_and(|a| {
                    a.textures
                        .iter()
                        .any(|t| t.src == mz_effects::am::TexSrc::Comp)
                })
            });
            let backdrop = if wants_backdrop {
                Some(
                    self.gpu
                        .copy_region(main.surface(), main.size, (x0, y0, lw, lh))?,
                )
            } else {
                None
            };
            let out = self.apply_effects(
                layer,
                &fx,
                ctx.seconds as f32,
                frame,
                req,
                area,
                subject,
                images,
                stats,
                (Some(am_layer), backdrop.as_ref().map(|b| &b.texture)),
            )?;
            if let Some(b) = backdrop {
                self.gpu.release_target(b);
            }
            out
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
    pub(super) fn draw_adjustment(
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
                    groups: mz_effects::am::groups(e),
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
        let surface = main.surface();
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
            (None, None),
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
    pub(super) fn composite(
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
        let surface = main.surface();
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

    /// Renders one top-level element alone into a layer covering `area` (layer parameters).
    pub(super) fn render_alone(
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
        let t = self.render_layer(area.w, area.h, |r, lm| {
            r.draw_element(&el, req, m, 1.0, Pass::All, lm, images, stats)
        })?;
        Ok(Some(t))
    }

    /// Renders `draw` into a fresh `w`×`h` layer (multisampled when the main pass is) and
    /// returns the resolved texture's target.
    pub(super) fn render_layer(
        &mut self,
        w: u32,
        h: u32,
        draw: impl FnOnce(&mut Self, &MainTarget<'_>) -> Result<(), RenderError>,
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
        let lm = MainTarget {
            target: Some(&out),
            msaa: msaa.as_ref(),
            size: (w, h),
        };
        let result = draw(self, &lm);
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
}

/// Per-frame values layered elements need.
pub(super) struct Frame<'a> {
    /// Scene px → output px.
    pub(super) k: f32,
    pub(super) viewport: Affine2,
    pub(super) world: &'a HashMap<Id, crate::layout::WorldTransform>,
    /// For a clipping mask: the element whose alpha it is clipped to.
    pub(super) clip_base: Option<Id>,
}

/// Where a layer sits in the output, and its size.
#[derive(Clone, Copy)]
pub(super) struct LayerArea {
    pub(super) x0: i32,
    pub(super) y0: i32,
    pub(super) w: u32,
    pub(super) h: u32,
}

/// The target the frame composites into, so layered elements can rebind it.
pub(super) struct MainTarget<'a> {
    pub(super) target: Option<&'a RenderTarget>,
    /// Drawing goes here (resolved into `target` at the end) when multisampling.
    pub(super) msaa: Option<&'a MsaaTarget>,
    pub(super) size: (u32, u32),
}

impl MainTarget<'_> {
    /// The surface to copy backdrops from.
    pub(super) fn surface(&self) -> mz_gpu::fx::Surface<'_> {
        match (self.msaa, self.target) {
            (Some(m), _) => mz_gpu::fx::Surface::Msaa(m),
            (None, Some(t)) => mz_gpu::fx::Surface::Target(t),
            _ => mz_gpu::fx::Surface::Window,
        }
    }
}

/// Whether an element needs an offscreen layer (decorations computed from its alpha).
pub(super) fn needs_layer(el: &Element) -> bool {
    let d = &el.decorations;
    // Erasers cut the drawing's own strokes, never what lies below it.
    let erases = matches!(&el.content, Content::Drawing(dr)
        if dr.strokes.iter().any(|s| s.tool == BrushTool::Eraser));
    // A group composited as one image keeps its children's blend modes inside it.
    let isolated = matches!(&el.content, Content::Group(g) if g.precompose == Precompose::Dynamic);
    erases
        || isolated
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

pub(super) struct ShadowFx {
    pub(super) color: Color,
    pub(super) offset: (f32, f32),
    pub(super) sigma: f32,
    pub(super) spread: f32,
}

pub(super) struct GlowFx {
    pub(super) color: Color,
    pub(super) sigma: f32,
    pub(super) intensity: f32,
}

/// Border bands in output pixels. Outside borders stack outwards from the edge and inside
/// borders inwards; centred ones straddle the edge. Softness feathers the edge away from the
/// shape (both edges for centred borders).
pub(super) fn border_bands(
    borders: &[Border],
    ctx: EvalCtx,
    k: f32,
) -> Vec<(Color, mz_gpu::fx::BorderBand)> {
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
/// The widest margin a layer around `output` can have and still fit in one texture (the layer
/// is the output plus a margin on each side, rounded up to 32 px). A shadow or glow thousands of
/// pixels wide is cut there instead of failing the frame.
pub(super) fn max_margin(max_texture: u32, output: (u32, u32)) -> f32 {
    let longest = output.0.max(output.1) as f32;
    ((max_texture as f32 - longest - 64.0) / 2.0).max(0.0)
}

pub(super) fn layer_rect(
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

/// The shader for blend modes the fixed-function blender cannot do.
pub(super) fn shader_blend(b: BlendMode) -> mz_gpu::fx::ShaderBlend {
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
        // Fixed-function multiply drops the source over transparent backdrops.
        BlendMode::Multiply => S::Multiply,
        BlendMode::Lighten => S::Lighten,
        // Luminosity, and the fixed-function modes never reach here.
        _ => S::Luminosity,
    }
}
