//! Running effect chains (ADR-0015) on element layers.

use super::*;

impl Renderer {
    /// Runs `fx` over `layer` in order; returns the result (same size as the layer).
    #[allow(clippy::too_many_arguments)]
    pub(super) fn apply_effects(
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
        am: (Option<AmLayer>, Option<&Texture>),
    ) -> Result<RenderTarget, RenderError> {
        use mz_effects::{Input, PassKind, TimeOp, Value};
        use mz_gpu::fx::Uniform;
        let (w, h) = (area.w, area.h);
        let mut current = layer;
        for f in fx {
            if let Some(a) = &f.def.am {
                if crate::native::is_element_fx(&f.def.id) {
                    continue;
                }
                // Gold's native copy and time effects re-draw the element itself.
                if let Some(sel) = subject {
                    if let Some(out) =
                        self.run_native(f, &current, sel, req, frame, area, images, stats)?
                    {
                        self.gpu.release_target(current);
                        current = out;
                        continue;
                    }
                }
                let fr = AmFrame {
                    w,
                    h,
                    k: frame.k,
                    seconds,
                    layer: am.0,
                    backdrop: am.1,
                };
                let out = self.run_am(f.def, a, &f.values, &f.groups, &current.texture, &fr, 0)?;
                self.gpu.release_target(current);
                current = out;
                continue;
            }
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
                                let world_at = |t: f64| {
                                    let w = crate::layout::world_matrices(req.scene, t);
                                    w.get(&sel.id).map_or(Affine2::IDENTITY, |w| w.matrix)
                                };
                                let to_layer =
                                    Affine2::translate(-(area.x0 as f32), -(area.y0 as f32))
                                        .then_after(frame.viewport);
                                let place_at = |t: f64| to_layer.then_after(world_at(t));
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
                                        self.render_layer(w, h, |r, lm| {
                                            r.draw_element(
                                                sel,
                                                &at(t),
                                                place_at(t),
                                                1.0,
                                                Pass::All,
                                                lm,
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
                                            let copy = self.render_layer(w, h, |r, lm| {
                                                r.draw_element(
                                                    sel,
                                                    &at(t),
                                                    place_at(t),
                                                    1.0,
                                                    Pass::All,
                                                    lm,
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
                                    TimeOp::Repeat => {
                                        let count = float("count").max(0.0) as usize;
                                        let (ox, oy) = (float("offset_x"), float("offset_y"));
                                        let (scale, rot) = (float("scale"), float("rotation"));
                                        let (fade, delay) = (float("fade"), float("delay"));
                                        let out = self.gpu.acquire_target(w, h, Format::Rgba8)?;
                                        self.gpu.bind_target(Some(&out), (w, h));
                                        self.gpu.clear([0.0; 4]);
                                        // The last copy first, so the original lands on top.
                                        for i in (0..=count).rev() {
                                            let t = (req.time - i as f64 * delay as f64).max(start);
                                            let m = world_at(t);
                                            let (px, py, k) = (m.e, m.f, i as f32);
                                            // Step around the element's own position.
                                            let step = Affine2::translate(px + ox * k, py + oy * k)
                                                .then_after(Affine2::rotate_deg(rot * k))
                                                .then_after(Affine2::scale(
                                                    scale.powi(i as i32),
                                                    scale.powi(i as i32),
                                                ))
                                                .then_after(Affine2::translate(-px, -py));
                                            let place = to_layer.then_after(step.then_after(m));
                                            let copy = self.render_layer(w, h, |r, lm| {
                                                r.draw_element(
                                                    sel,
                                                    &at(t),
                                                    place,
                                                    1.0,
                                                    Pass::All,
                                                    lm,
                                                    images,
                                                    stats,
                                                )
                                            })?;
                                            let a = (1.0 - fade.clamp(0.0, 1.0)).powi(i as i32);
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
                                Value::Vec3(x) => Uniform::V3(x),
                                Value::Vec4(x) => Uniform::V4(x),
                                Value::Mat4(x) => Uniform::M4(x),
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
    pub(super) fn lut_texture(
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
}

/// An effect instance resolved for this frame.
pub(super) struct ActiveEffect<'a> {
    pub(super) def: &'a mz_effects::EffectDef,
    pub(super) values: std::collections::BTreeMap<String, mz_effects::Value>,
    /// The shader groups a Gold effect's script picked this frame.
    pub(super) groups: Vec<i32>,
}
