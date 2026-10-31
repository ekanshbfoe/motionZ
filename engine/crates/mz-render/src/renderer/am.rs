//! The AM runtime (ADR-0024): runs Gold Motion effects over the whole output frame with the
//! built-in uniforms their shaders expect.
//!
//! Coordinates follow AM: `acScreenNorm` and `acLayerNorm` are 0..1 with the origin at the
//! bottom left, matrices are applied as `v * M`, and pixel sizes (`acScreenSize`, image sizes) are
//! project ("virtual") pixels, so an effect looks the same at preview and export resolution.

use std::collections::BTreeMap;

use mz_effects::am::{AmEffect, TexSrc};
use mz_effects::{EffectDef, Value};
use mz_gpu::fx::Uniform;

use super::*;

/// Where the layer is, for the layer uniforms. Without it the layer is the whole frame
/// (adjustment layers, camera-projected layers).
#[derive(Clone, Copy)]
pub(super) struct AmLayer {
    /// Local bounds `[x0, y0, x1, y1]`.
    pub(super) local: [f32; 4],
    /// Local → output px of the effect area.
    pub(super) m: Affine2,
    /// The element's span in seconds.
    pub(super) start: f32,
    pub(super) end: f32,
    /// Movement since the previous frame: project px (y up), degrees, and scale.
    pub(super) velocity: [f32; 2],
    pub(super) angular: f32,
    pub(super) scale_velocity: f32,
}

impl AmLayer {
    /// The layer at `local` placed by `m` now and by `prev` one frame earlier (both local →
    /// output px); `k` is output px per project px.
    pub(super) fn new(
        local: [f32; 4],
        m: Affine2,
        prev: Affine2,
        k: f32,
        span: (f32, f32),
    ) -> Self {
        let c = Vec2::new((local[0] + local[2]) / 2.0, (local[1] + local[3]) / 2.0);
        let (now, before) = (m.apply(c), prev.apply(c));
        let turn = |a: Affine2| a.b.atan2(a.a).to_degrees();
        let mut angular = turn(m) - turn(prev);
        if angular > 180.0 {
            angular -= 360.0;
        } else if angular < -180.0 {
            angular += 360.0;
        }
        let size = |a: Affine2| a.determinant().abs().sqrt() / k;
        AmLayer {
            local,
            m,
            start: span.0,
            end: span.1,
            velocity: [(now.x - before.x) / k, -(now.y - before.y) / k],
            angular,
            scale_velocity: size(m) - size(prev),
        }
    }
}

/// Everything an AM effect run needs besides its definition.
pub(super) struct AmFrame<'a> {
    pub(super) w: u32,
    pub(super) h: u32,
    /// Output px per project px.
    pub(super) k: f32,
    pub(super) seconds: f32,
    pub(super) layer: Option<AmLayer>,
    /// The composition under the layer, when an effect asks for it.
    pub(super) backdrop: Option<&'a Texture>,
}

/// A 2-D affine as a 4×4 matrix laid out for `v * M` in GLSL (row-major upload).
fn row_major(m: Affine2) -> [f32; 16] {
    [
        m.a, m.c, 0.0, m.e, //
        m.b, m.d, 0.0, m.f, //
        0.0, 0.0, 1.0, 0.0, //
        0.0, 0.0, 0.0, 1.0,
    ]
}

fn mat3_row_major(m: Affine2) -> [f32; 9] {
    [m.a, m.c, m.e, m.b, m.d, m.f, 0.0, 0.0, 1.0]
}

impl AmFrame<'_> {
    /// Layer-normalised → screen-normalised (both y up).
    fn layer_to_screen(&self) -> Affine2 {
        let Some(l) = self.layer else {
            return Affine2::IDENTITY;
        };
        let [x0, _, x1, y1] = l.local;
        let y0 = l.local[1];
        let to_local = Affine2 {
            a: x1 - x0,
            b: 0.0,
            c: 0.0,
            d: -(y1 - y0),
            e: x0,
            f: y1,
        };
        let to_norm = Affine2 {
            a: 1.0 / self.w as f32,
            b: 0.0,
            c: 0.0,
            d: -1.0 / self.h as f32,
            e: 0.0,
            f: 1.0,
        };
        to_norm.then_after(l.m).then_after(to_local)
    }

    /// The built-in uniforms for pass `pass` of iteration `iter`.
    fn builtins(&self, am: &AmEffect, pass: i32, iter: i32) -> Vec<(String, Uniform)> {
        let (vw, vh) = (self.w as f32 / self.k, self.h as f32 / self.k);
        let l2s = self.layer_to_screen();
        let s2l = l2s.inverse().unwrap_or(Affine2::IDENTITY);
        let centre = l2s.apply(Vec2::new(0.5, 0.5));
        let col = |x: f32, y: f32| (x * vw).hypot(y * vh);
        let size = [col(l2s.a, l2s.b), col(l2s.c, l2s.d)];
        let pivot = self.layer.map_or([0.5, 0.5], |l| {
            let [x0, y0, x1, y1] = l.local;
            [
                (0.0 - x0) / (x1 - x0).max(1e-6),
                (y1 - 0.0) / (y1 - y0).max(1e-6),
            ]
        });
        let scale = self.layer.map_or([1.0, 1.0], |l| {
            [l.m.a.hypot(l.m.b) / self.k, l.m.c.hypot(l.m.d) / self.k]
        });
        let vtor = if am.flip_y {
            Affine2 {
                d: -1.0,
                f: 1.0,
                ..Affine2::IDENTITY
            }
        } else {
            Affine2::IDENTITY
        };
        let (start, end) = self.layer.map_or((0.0, 0.0), |l| (l.start, l.end));
        let (vel, ang, svel) = self.layer.map_or(([0.0; 2], 0.0, 0.0), |l| {
            (l.velocity, l.angular, l.scale_velocity)
        });
        vec![
            ("acProjectSize".into(), Uniform::V2([vw, vh])),
            ("acScreenSize".into(), Uniform::V2([vw, vh])),
            (
                "acPreviewSize".into(),
                Uniform::V2([self.w as f32, self.h as f32]),
            ),
            ("acLayerScale".into(), Uniform::V2(scale)),
            (
                "acLayerCenter".into(),
                Uniform::V2([centre.x * vw, centre.y * vh]),
            ),
            (
                "acLayerCenterNorm".into(),
                Uniform::V2([centre.x, centre.y]),
            ),
            ("acLayerPivot".into(), Uniform::V2(pivot)),
            ("acLayerSize".into(), Uniform::V2(size)),
            (
                "acLayerSizeNorm".into(),
                Uniform::V2([size[0] / vw, size[1] / vh]),
            ),
            ("acVelocity".into(), Uniform::V2(vel)),
            ("acAngularVelocity".into(), Uniform::F(ang)),
            ("acScaleVelocity".into(), Uniform::F(svel)),
            ("acTime".into(), Uniform::F(self.seconds)),
            ("acStartTime".into(), Uniform::F(start)),
            ("acEndTime".into(), Uniform::F(end)),
            ("acPass".into(), Uniform::I(pass)),
            ("acIter".into(), Uniform::I(iter)),
            ("acLayerTransform".into(), Uniform::M3(mat3_row_major(l2s))),
            ("acScreenToLayer".into(), Uniform::M4(row_major(s2l))),
            ("acLayerToScreen".into(), Uniform::M4(row_major(l2s))),
            ("acVtoRSpace".into(), Uniform::M4(row_major(vtor))),
            ("acShowGuides".into(), Uniform::B(false)),
        ]
    }
}

fn param_uniform(v: &Value) -> Option<Uniform> {
    Some(match *v {
        Value::Float(x) => Uniform::F(x),
        Value::Int(x) => Uniform::I(x),
        Value::Bool(x) => Uniform::B(x),
        Value::Vec2(x) => Uniform::V2(x),
        Value::Vec3(x) => Uniform::V3(x),
        Value::Vec4(x) => Uniform::V4(x),
        Value::Mat4(x) => Uniform::M4(x),
        Value::Layer(_) | Value::Lut(_) => return None,
    })
}

impl Renderer {
    /// Runs one AM effect over `content` (the frame-sized layer); returns a frame-sized result
    /// and leaves `content` to the caller.
    #[allow(clippy::too_many_arguments)]
    pub(super) fn run_am(
        &mut self,
        def: &EffectDef,
        am: &AmEffect,
        values: &BTreeMap<String, Value>,
        groups: &[i32],
        content: &Texture,
        fr: &AmFrame<'_>,
        depth: u32,
    ) -> Result<RenderTarget, RenderError> {
        // Each picked shader group runs in turn on the previous one's result; a script that
        // picks none leaves the layer as it is.
        let mut out: Option<RenderTarget> = None;
        for &g in groups {
            let src = out.as_ref().map_or(content, |t| &t.texture).clone();
            let next = self.run_am_group(def, am, values, g, &src, fr, depth)?;
            if let Some(old) = out.replace(next) {
                self.gpu.release_target(old);
            }
        }
        match out {
            Some(o) => Ok(o),
            None => Ok(self.gpu.resample(content, fr.w, fr.h)?),
        }
    }

    /// A bundled effect image as a texture (uploaded once).
    fn am_image(&mut self, path: &str) -> Result<Option<Texture>, RenderError> {
        if let Some(t) = self.am_images.get(path) {
            return Ok(t.clone());
        }
        let t = match mz_effects::am::image(path) {
            Some((w, h, px)) => Some(self.gpu.upload_rgba8(w, h, &px, false)?),
            None => None,
        };
        self.am_images.insert(path.to_owned(), t.clone());
        Ok(t)
    }

    /// One shader group's pass chain.
    #[allow(clippy::too_many_arguments)]
    fn run_am_group(
        &mut self,
        def: &EffectDef,
        am: &AmEffect,
        values: &BTreeMap<String, Value>,
        group: i32,
        content: &Texture,
        fr: &AmFrame<'_>,
        depth: u32,
    ) -> Result<RenderTarget, RenderError> {
        let (w, h) = (fr.w, fr.h);
        let iterations = am
            .iterations
            .as_ref()
            .and_then(|p| match values.get(p) {
                Some(Value::Float(v)) => Some(v.round().max(0.0) as i32),
                Some(Value::Int(v)) => Some((*v).max(0)),
                _ => None,
            })
            .unwrap_or(1)
            .clamp(1, 64);
        let default_pass = [mz_effects::am::AmPass::default()];
        let passes: &[mz_effects::am::AmPass] = if am.passes.is_empty() {
            &default_pass
        } else {
            &am.passes
        };
        let Some(shader) = am.shader(group) else {
            return Ok(self.gpu.resample(content, w, h)?);
        };
        let key = format!("am:{}:{}", def.id, shader.group);
        let vs = mz_effects::am::vertex_source(def, am, shader);
        let fs = mz_effects::am::fragment_source(def, am, shader);
        let mut buffers: Vec<(String, RenderTarget)> = Vec::new();
        let mut input: Option<RenderTarget> = None;
        let mut output: Option<RenderTarget> = None;
        for iter in 0..iterations {
            for (i, pass) in passes.iter().enumerate() {
                let ds = pass
                    .target
                    .as_ref()
                    .and_then(|t| am.textures.iter().find(|x| &x.id == t))
                    .map_or(1.0, |t| t.downsample);
                let (tw, th) = (
                    ((w as f32 / ds).ceil() as u32).max(1),
                    ((h as f32 / ds).ceil() as u32).max(1),
                );
                let cur = input.as_ref().map_or(content, |t| &t.texture).clone();
                let dst = match pass.effect.as_deref() {
                    Some(other) if depth < 4 => {
                        let nested = mz_effects::registry().get(other);
                        match nested.and_then(|d| d.am.clone().map(|a| (d, a))) {
                            Some((d, a)) => {
                                let mut v = d.values(
                                    &mz_effects::default_instance(d),
                                    mz_model::EvalCtx::new(0.0, fr.seconds as f64),
                                    fr.k,
                                );
                                for (name, val) in v.iter_mut() {
                                    if let Some(p) = values.get(name) {
                                        if std::mem::discriminant(p) == std::mem::discriminant(val)
                                        {
                                            *val = *p;
                                        }
                                    }
                                }
                                for (name, x) in &pass.values {
                                    v.insert(name.clone(), Value::Float(*x));
                                }
                                let out = self.run_am(d, &a, &v, &[0], &cur, fr, depth + 1)?;
                                if (tw, th) == (w, h) {
                                    out
                                } else {
                                    let r = self.gpu.resample(&out.texture, tw, th)?;
                                    self.gpu.release_target(out);
                                    r
                                }
                            }
                            None => self.gpu.resample(&cur, tw, th)?,
                        }
                    }
                    _ => {
                        let dst = self.gpu.acquire_target(tw, th, Format::Rgba8)?;
                        let mut textures: Vec<(String, Texture)> = Vec::new();
                        let mut uniforms = fr.builtins(am, i as i32, iter);
                        for t in &am.textures {
                            let (tex, size) = match &t.src {
                                TexSrc::Content => (cur.clone(), (w, h)),
                                TexSrc::Comp => (fr.backdrop.unwrap_or(&cur).clone(), (w, h)),
                                TexSrc::Buffer => match buffers.iter().find(|(n, _)| n == &t.id) {
                                    Some((_, b)) => (b.texture.clone(), (b.width(), b.height())),
                                    None => (cur.clone(), (w, h)),
                                },
                                TexSrc::Image(path) => match self.am_image(path)? {
                                    Some(t) => {
                                        let size = (t.width, t.height);
                                        (t, size)
                                    }
                                    None => (cur.clone(), (w, h)),
                                },
                            };
                            textures.push((format!("{}.texture", t.id), tex));
                            uniforms.push((
                                format!("{}.size", t.id),
                                Uniform::V2([size.0 as f32 / fr.k, size.1 as f32 / fr.k]),
                            ));
                        }
                        for (name, v) in values {
                            if let Some(u) = param_uniform(v) {
                                uniforms.push((name.clone(), u));
                            }
                        }
                        for (name, x) in &am.constants {
                            if !values.contains_key(name) {
                                uniforms.push((name.clone(), Uniform::F(*x)));
                            }
                        }
                        let tex_refs: Vec<(&str, &Texture)> =
                            textures.iter().map(|(n, t)| (n.as_str(), t)).collect();
                        let uni_refs: Vec<(&str, Uniform)> =
                            uniforms.iter().map(|(n, u)| (n.as_str(), *u)).collect();
                        self.gpu.bind_target(Some(&dst), (tw, th));
                        self.gpu.clear([0.0; 4]);
                        self.gpu
                            .effect_pass_vs(&key, &vs, &fs, &dst, &tex_refs, &uni_refs)?;
                        dst
                    }
                };
                match &pass.target {
                    Some(name) => {
                        if let Some(at) = buffers.iter().position(|(n, _)| n == name) {
                            let (_, old) = buffers.remove(at);
                            self.gpu.release_target(old);
                        }
                        buffers.push((name.clone(), dst));
                    }
                    None => {
                        if let Some(old) = output.replace(dst) {
                            self.gpu.release_target(old);
                        }
                    }
                }
            }
            // The next iteration works on this one's result.
            if iter + 1 < iterations {
                if let Some(o) = output.take() {
                    if let Some(old) = input.replace(o) {
                        self.gpu.release_target(old);
                    }
                }
            }
        }
        for (_, b) in buffers {
            self.gpu.release_target(b);
        }
        let out = match output {
            Some(o) => {
                if let Some(i) = input {
                    self.gpu.release_target(i);
                }
                o
            }
            // No pass wrote the output: the last iteration's input carries on.
            None => match input {
                Some(i) => i,
                None => self.gpu.resample(content, w, h)?,
            },
        };
        Ok(out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn velocity_is_per_frame_in_project_px_y_up() {
        let local = [-10.0, -10.0, 10.0, 10.0];
        let now = Affine2::translate(110.0, 50.0).then_after(Affine2::rotate_deg(10.0));
        let prev = Affine2::translate(100.0, 60.0);
        let l = AmLayer::new(local, now, prev, 2.0, (0.0, 1.0));
        assert_eq!(l.velocity, [5.0, 5.0]);
        assert!((l.angular - 10.0).abs() < 1e-4);
        assert!(l.scale_velocity.abs() < 1e-6);
    }

    #[test]
    fn layer_norm_maps_onto_the_layer_in_screen_norm() {
        // A 100×50 layer whose local origin is its centre, placed at (300, 200) in a 400×400
        // frame at k = 1.
        let fr = AmFrame {
            w: 400,
            h: 400,
            k: 1.0,
            seconds: 0.0,
            layer: Some(AmLayer {
                local: [-50.0, -25.0, 50.0, 25.0],
                m: Affine2::translate(300.0, 200.0),
                start: 0.0,
                end: 1.0,
                velocity: [0.0; 2],
                angular: 0.0,
                scale_velocity: 0.0,
            }),
            backdrop: None,
        };
        let m = fr.layer_to_screen();
        // Bottom-left of the layer: x 250, y 225 px (y down) → (0.625, 0.4375) y up.
        let p = m.apply(Vec2::new(0.0, 0.0));
        assert!(
            (p.x - 0.625).abs() < 1e-6 && (p.y - 0.4375).abs() < 1e-6,
            "{p:?}"
        );
        let c = m.apply(Vec2::new(0.5, 0.5));
        assert!(
            (c.x - 0.75).abs() < 1e-6 && (c.y - 0.5).abs() < 1e-6,
            "{c:?}"
        );
    }
}
