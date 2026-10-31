//! Gold's native copy and time effects in the effect chain (see [`crate::native`]).

use super::*;
use crate::native::{self, Copies, Outline, Params};

impl Renderer {
    /// Runs `f` when it is a native copy or time effect of `sel`; `None` for anything else.
    #[allow(clippy::too_many_arguments)]
    pub(super) fn run_native(
        &mut self,
        f: &ActiveEffect<'_>,
        input: &RenderTarget,
        sel: &Element,
        req: &RenderRequest<'_>,
        frame: &Frame<'_>,
        area: LayerArea,
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<Option<RenderTarget>, RenderError> {
        let id = f.def.id.as_str();
        if !native::is_copies(id) {
            return Ok(None);
        }
        let p = Params(&f.values);
        let ctx = sel.ctx_at(req.time);
        let world = frame
            .world
            .get(&sel.id)
            .map_or(Affine2::IDENTITY, |w| w.matrix);
        let a = world.apply(sel.transform.anchor.sample(ctx));
        let anchor = [a.x, a.y];
        // The layer beneath, for Repeat Along Path: its outline in scene px.
        let beneath = req
            .scene
            .elements
            .iter()
            .position(|e| e.id == sel.id)
            .and_then(|i| i.checked_sub(1))
            .map(|i| &*req.scene.elements[i]);
        let outline = beneath.and_then(|b| {
            let mz_model::content::Content::Shape(sh) = &b.content else {
                return None;
            };
            let (path, _) = mz_vector::geometry_path(&sh.geometry, b.ctx_at(req.time));
            let m = frame.world.get(&b.id)?.matrix;
            // Closed when its ends meet.
            let ends = (
                strokeops::point_along(&path, 0.0),
                strokeops::point_along(&path, 1.0),
            );
            let closed = match ends {
                (Some((a, _)), Some((b, _))) => (a[0] - b[0]).hypot(a[1] - b[1]) < 1e-3,
                _ => false,
            };
            Some((path, m, closed))
        });
        let at = |t: f32| {
            let (path, m, _) = outline.as_ref()?;
            let (pt, d) = strokeops::point_along(path, t)?;
            let q = m.apply(Vec2::new(pt[0], pt[1]));
            Some((
                [q.x, q.y],
                [m.a * d[0] + m.c * d[1], m.b * d[0] + m.d * d[1]],
            ))
        };
        let path = Outline {
            at: &at,
            closed: outline.as_ref().is_some_and(|o| o.2),
        };
        let copies = if id == native::ECHO_KEYFRAMES {
            native::echo_copies(&p)
        } else {
            native::repeat_copies(id, &p, anchor, path)
        };
        let out = self.draw_copies(&copies, input, sel, anchor, req, frame, area, images, stats)?;
        Ok(Some(out))
    }

    /// Draws `copies` of the layer: from its image, or re-rendered when a copy shows another
    /// time.
    #[allow(clippy::too_many_arguments)]
    fn draw_copies(
        &mut self,
        copies: &Copies,
        input: &RenderTarget,
        sel: &Element,
        anchor: [f32; 2],
        req: &RenderRequest<'_>,
        frame: &Frame<'_>,
        area: LayerArea,
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<RenderTarget, RenderError> {
        let (w, h) = (area.w, area.h);
        let full = Affine2::scale(w as f32, h as f32);
        // Scene px → this layer's px.
        let to_layer =
            Affine2::translate(-(area.x0 as f32), -(area.y0 as f32)).then_after(frame.viewport);
        let from_layer = to_layer.inverse().unwrap_or(Affine2::IDENTITY);
        let around = |rel: Affine2| {
            to_layer
                .then_after(Affine2::translate(anchor[0], anchor[1]))
                .then_after(rel)
                .then_after(Affine2::translate(-anchor[0], -anchor[1]))
                .then_after(from_layer)
        };
        // The layer filled with the fill colour, for tinted copies.
        let tinted = if copies.list.iter().any(|c| c.tint > 0.0) {
            let t = self.gpu.acquire_target(w, h, Format::Rgba8)?;
            self.gpu.bind_target(Some(&t), (w, h));
            self.gpu.clear([0.0; 4]);
            let [r, g, b] = copies.fill;
            self.gpu
                .draw_alpha_tint(&input.texture, affine6(full), [r, g, b, 1.0], 1.0)?;
            Some(t)
        } else {
            None
        };
        let scratch = if tinted.is_some() {
            Some(self.gpu.acquire_target(w, h, Format::Rgba8)?)
        } else {
            None
        };
        let out = self.gpu.acquire_target(w, h, Format::Rgba8)?;
        self.gpu.bind_target(Some(&out), (w, h));
        self.gpu.clear([0.0; 4]);
        let (start, end) = (sel.span.start as f64, sel.span.end as f64);
        for c in &copies.list {
            if c.alpha <= 0.0 {
                continue;
            }
            let place = affine6(around(c.rel).then_after(full));
            // A copy from the past: the element drawn as it was then.
            let past = if c.back != 0.0 {
                // Keyframes hold before the first and after the last.
                let t = (req.time - c.back as f64 * 1000.0).clamp(start, (end - 1.0).max(start));
                let m = crate::layout::world_matrices(req.scene, t)
                    .get(&sel.id)
                    .map_or(Affine2::IDENTITY, |w| w.matrix);
                let at = RenderRequest {
                    document: req.document,
                    scene: req.scene,
                    time: t,
                    output: req.output,
                };
                let place = to_layer.then_after(m);
                Some(self.render_layer(w, h, |r, lm| {
                    r.draw_element(sel, &at, place, 1.0, Pass::All, lm, images, stats)
                })?)
            } else {
                None
            };
            let src = past.as_ref().map_or(&input.texture, |t| &t.texture);
            match (&tinted, &scratch) {
                (Some(tint), Some(s)) if c.tint > 0.0 => {
                    // (1 − k)·layer + k·fill, built additively, then composited once.
                    self.gpu.bind_target(Some(s), (w, h));
                    self.gpu.clear([0.0; 4]);
                    let k = c.tint;
                    self.gpu.draw_quad(mz_gpu::QuadDraw {
                        texture: src,
                        transform: place,
                        tint: [1.0 - k; 4],
                        blend: BlendState::Add,
                    });
                    self.gpu.draw_quad(mz_gpu::QuadDraw {
                        texture: &tint.texture,
                        transform: place,
                        tint: [k; 4],
                        blend: BlendState::Add,
                    });
                    self.gpu.bind_target(Some(&out), (w, h));
                    self.gpu.draw_quad(mz_gpu::QuadDraw {
                        texture: &s.texture,
                        transform: affine6(full),
                        tint: [c.alpha; 4],
                        blend: BlendState::Over,
                    });
                }
                _ => {
                    self.gpu.bind_target(Some(&out), (w, h));
                    self.gpu.draw_quad(mz_gpu::QuadDraw {
                        texture: src,
                        transform: place,
                        tint: [c.alpha; 4],
                        blend: BlendState::Over,
                    });
                }
            }
            if let Some(t) = past {
                self.gpu.release_target(t);
            }
        }
        for t in [tinted, scratch].into_iter().flatten() {
            self.gpu.release_target(t);
        }
        Ok(out)
    }
}
