//! 3D layers and the camera (spec 05 §6.6–6.7). A 3D element renders flat into a layer in its
//! own local space; the layer is then drawn through a homography that applies the element's
//! tilt, rotation and depth and the camera's view and projection. Elements are sorted back to
//! front by depth; fog and depth of field follow each element's distance from the camera.

use mz_model::content::{CameraSettings, Projection};

use super::*;

type Mat3 = [[f32; 3]; 3];

fn mul(a: &Mat3, b: &Mat3) -> Mat3 {
    let mut m = [[0.0; 3]; 3];
    for (i, row) in m.iter_mut().enumerate() {
        for (j, v) in row.iter_mut().enumerate() {
            *v = (0..3).map(|k| a[i][k] * b[k][j]).sum();
        }
    }
    m
}

fn apply(a: &Mat3, v: [f32; 3]) -> [f32; 3] {
    [0, 1, 2].map(|i| a[i][0] * v[0] + a[i][1] * v[1] + a[i][2] * v[2])
}

fn transpose(a: &Mat3) -> Mat3 {
    [0, 1, 2].map(|i| [0, 1, 2].map(|j| a[j][i]))
}

/// Rotation: X tilt, then Y tilt, then the on-screen rotation (all degrees).
fn rotation(tilt_x: f32, tilt_y: f32, rot: f32) -> Mat3 {
    let (sx, cx) = tilt_x.to_radians().sin_cos();
    let (sy, cy) = tilt_y.to_radians().sin_cos();
    let (sz, cz) = rot.to_radians().sin_cos();
    let rx = [[1.0, 0.0, 0.0], [0.0, cx, -sx], [0.0, sx, cx]];
    let ry = [[cy, 0.0, sy], [0.0, 1.0, 0.0], [-sy, 0.0, cy]];
    let rz = [[cz, -sz, 0.0], [sz, cz, 0.0], [0.0, 0.0, 1.0]];
    mul(&rz, &mul(&ry, &rx))
}

/// A camera resolved for one frame, in scene pixels.
pub(super) struct Camera {
    /// Distance at which one scene px maps to one screen px.
    zoom: f32,
    eye: [f32; 3],
    /// World → camera rotation.
    view: Mat3,
    centre: (f32, f32),
    ortho: bool,
    fog: Option<([f32; 3], f32, f32, f32)>,
    focus: Option<(f32, f32, f32)>,
}

impl Camera {
    fn new(scene: &Scene, s: Option<(&CameraSettings, &Element)>, ctx: Option<EvalCtx>) -> Self {
        let (w, h) = (scene.width as f32, scene.height as f32);
        let fov = s
            .zip(ctx)
            .map_or(60.0, |(c, ctx)| c.0.fov.sample(ctx).clamp(1.0, 170.0));
        let zoom = (w.max(h) / 2.0) / (fov.to_radians() / 2.0).tan();
        let centre = (w / 2.0, h / 2.0);
        let (eye, view, ortho, fog, focus) = match (s, ctx) {
            (Some((c, el)), Some(ctx)) => {
                let t = el.transform.sample(ctx);
                // The camera's position is where it looks at; the eye sits `zoom` in front.
                let eye = [t.position.x, t.position.y, t.position.z - zoom];
                let view = transpose(&rotation(t.tilt.x, t.tilt.y, t.rotation));
                let fog = c.fog.as_ref().map(|f| {
                    let col = f.color.sample(ctx);
                    (
                        [col.r, col.g, col.b],
                        col.a,
                        f.near.sample(ctx),
                        f.far.sample(ctx),
                    )
                });
                let focus = c.focus.as_ref().map(|f| {
                    (
                        f.distance.sample(ctx),
                        f.depth.sample(ctx).max(0.0),
                        f.strength.sample(ctx).max(0.0),
                    )
                });
                (
                    eye,
                    view,
                    c.projection == Projection::Orthographic,
                    fog,
                    focus,
                )
            }
            _ => (
                [centre.0, centre.1, -zoom],
                [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]],
                false,
                None,
                None,
            ),
        };
        Camera {
            zoom,
            eye,
            view,
            centre,
            ortho,
            fog,
            focus,
        }
    }

    /// The scene's active camera, or a default 60° perspective when `force` (tilted layers
    /// without a camera).
    pub(super) fn for_scene(scene: &Scene, t_ms: i64, time: f64, force: bool) -> Option<Camera> {
        let cam = scene.elements.iter().find_map(|e| match &e.content {
            Content::Camera(c) if e.is_active_at(t_ms) => Some((c, e.as_ref())),
            _ => None,
        });
        match cam {
            Some((c, e)) => Some(Camera::new(scene, Some((c, e)), Some(e.ctx_at(time)))),
            None if force => Some(Camera::new(scene, None, None)),
            None => None,
        }
    }

    /// Camera-space position of a world point.
    fn to_camera(&self, p: [f32; 3]) -> [f32; 3] {
        apply(
            &self.view,
            [p[0] - self.eye[0], p[1] - self.eye[1], p[2] - self.eye[2]],
        )
    }
}

/// Whether an element is placed in 3D on its own (tilted or off the z = 0 plane).
pub(super) fn is_tilted(el: &Element, ctx: EvalCtx) -> bool {
    let t = el.transform.sample(ctx);
    t.tilt.x != 0.0 || t.tilt.y != 0.0 || t.position.z != 0.0
}

/// An element's plane in world space: `local (u, v)` ↦ `origin + u·ex + v·ey`.
struct Plane {
    ex: [f32; 3],
    ey: [f32; 3],
    origin: [f32; 3],
}

/// `parent` is the parent's 2D world matrix (layer parenting moves the plane within x, y).
fn plane(el: &Element, ctx: EvalCtx, parent: Affine2) -> Plane {
    let t = el.transform.sample(ctx);
    let r = rotation(t.tilt.x, t.tilt.y, t.rotation);
    let ex = apply(&r, [t.scale.x, 0.0, 0.0]);
    let ey = apply(&r, [0.0, t.scale.y, 0.0]);
    let a = (t.anchor.x, t.anchor.y);
    let origin = [0, 1, 2]
        .map(|i| [t.position.x, t.position.y, t.position.z][i] - ex[i] * a.0 - ey[i] * a.1);
    let p = parent;
    let vec = |v: [f32; 3]| [p.a * v[0] + p.c * v[1], p.b * v[0] + p.d * v[1], v[2]];
    let o = vec(origin);
    Plane {
        ex: vec(ex),
        ey: vec(ey),
        origin: [o[0] + p.e, o[1] + p.f, o[2]],
    }
}

impl Plane {
    fn at(&self, u: f32, v: f32) -> [f32; 3] {
        [0, 1, 2].map(|i| self.origin[i] + self.ex[i] * u + self.ey[i] * v)
    }
}

/// Depth (camera z) of an element's centre, for sorting, fog and focus.
pub(super) fn depth(
    cam: &Camera,
    el: &Element,
    ctx: EvalCtx,
    parent: Affine2,
    local: [f32; 4],
) -> f32 {
    let p = plane(el, ctx, parent);
    let c = p.at((local[0] + local[2]) / 2.0, (local[1] + local[3]) / 2.0);
    cam.to_camera(c)[2]
}

impl Renderer {
    /// Draws one element in 3D through `cam`; `base` maps scene px to target px.
    #[allow(clippy::too_many_arguments)]
    pub(super) fn draw_3d(
        &mut self,
        el: &Element,
        req: &RenderRequest<'_>,
        cam: &Camera,
        parent: Affine2,
        base: Affine2,
        opacity: f32,
        main: &MainTarget<'_>,
        images: &mut dyn ImageProvider,
        stats: &mut FrameStats,
    ) -> Result<(), RenderError> {
        let ctx = el.ctx_at(req.time);
        let Some(local) = self.local_bounds(el, ctx) else {
            return Ok(());
        };
        let p = plane(el, ctx, parent);
        let corners = [
            p.at(local[0], local[1]),
            p.at(local[2], local[1]),
            p.at(local[2], local[3]),
            p.at(local[0], local[3]),
        ]
        .map(|c| cam.to_camera(c));
        // Anything at or behind the eye cannot be projected; such layers are skipped.
        let near = 1.0;
        if !cam.ortho && corners.iter().any(|c| c[2] <= near) {
            return Ok(());
        }
        let k = base.determinant().abs().sqrt();
        let zc = (corners.iter().map(|c| c[2]).sum::<f32>() / 4.0).max(near);
        let t = el.transform.sample(ctx);
        // Layer resolution: about one layer px per output px at the element's depth.
        let perspective = if cam.ortho { 1.0 } else { cam.zoom / zc };
        let scale = t.scale.x.abs().max(t.scale.y.abs()).max(1e-3);
        let (bw, bh) = (local[2] - local[0], local[3] - local[1]);
        let d = (k * perspective * scale)
            .min(2048.0 / bw.max(1.0))
            .min(2048.0 / bh.max(1.0))
            .max(0.05);
        let pad = 1.0 / d;
        let (x0, y0) = (local[0] - pad, local[1] - pad);
        let (lw, lh) = (
            ((bw + 2.0 * pad) * d).ceil().max(1.0) as u32,
            ((bh + 2.0 * pad) * d).ceil().max(1.0) as u32,
        );
        let to_layer = Affine2::scale(d, d).then_after(Affine2::translate(-x0, -y0));
        let mut layer = self.render_layer(lw, lh, |r, lm| {
            r.draw_element(el, req, to_layer, 1.0, Pass::All, lm, images, stats)
        })?;
        // Effects run in the layer's flat space before projection.
        let fx: Vec<ActiveEffect<'_>> = el
            .effects
            .iter()
            .filter(|e| e.enabled)
            .filter_map(|e| {
                let def = mz_effects::registry().get(&e.effect)?;
                Some(ActiveEffect {
                    def,
                    values: def.values(e, ctx, d),
                    groups: mz_effects::am::groups(e),
                })
            })
            .collect();
        if !fx.is_empty() {
            let world = HashMap::new();
            let frame = Frame {
                k: d,
                viewport: to_layer,
                world: &world,
                clip_base: None,
            };
            let area = LayerArea {
                x0: 0,
                y0: 0,
                w: lw,
                h: lh,
            };
            layer = self.apply_effects(
                layer,
                &fx,
                ctx.seconds as f32,
                &frame,
                req,
                area,
                None,
                images,
                stats,
                (None, None),
            )?;
        }
        // Depth of field: `strength` 1 blurs by 1 scene px per 10 px outside the sharp band.
        if let Some((dist, band, strength)) = cam.focus {
            let excess = ((zc - cam.zoom) - dist).abs() - band / 2.0;
            let sigma = strength * excess.max(0.0) / 10.0 / 2.0 * d;
            if sigma > 0.3 {
                let b = self.gpu.blur(&layer.texture, sigma)?;
                self.gpu.release_target(layer);
                layer = b;
            }
        }
        let (fog, fog_amount) = match cam.fog {
            Some((c, a, n, f)) => {
                let z = zc - cam.zoom;
                (c, a * ((z - n) / (f - n).max(1e-3)).clamp(0.0, 1.0))
            }
            None => ([0.0; 3], 0.0),
        };
        // Homography: layer uv → local → world → camera → screen → target.
        let a: Mat3 = [
            [bw + 2.0 * pad, 0.0, x0],
            [0.0, bh + 2.0 * pad, y0],
            [0.0, 0.0, 1.0],
        ];
        let rel = [0, 1, 2].map(|i| p.origin[i] - cam.eye[i]);
        let world: Mat3 = [0, 1, 2].map(|i| [p.ex[i], p.ey[i], rel[i]]);
        let c = mul(&cam.view, &world);
        let proj: Mat3 = if cam.ortho {
            [
                [c[0][0], c[0][1], c[0][2] + cam.centre.0],
                [c[1][0], c[1][1], c[1][2] + cam.centre.1],
                [0.0, 0.0, 1.0],
            ]
        } else {
            let kmat = [
                [cam.zoom, 0.0, cam.centre.0],
                [0.0, cam.zoom, cam.centre.1],
                [0.0, 0.0, 1.0],
            ];
            mul(&kmat, &c)
        };
        let vp: Mat3 = [
            [base.a, base.c, base.e],
            [base.b, base.d, base.f],
            [0.0, 0.0, 1.0],
        ];
        let h = mul(&vp, &mul(&proj, &a));
        self.bind_main(main);
        self.gpu.draw_quad_projective(
            &layer.texture,
            [
                h[0][0], h[0][1], h[0][2], h[1][0], h[1][1], h[1][2], h[2][0], h[2][1], h[2][2],
            ],
            [opacity; 4],
            fog,
            fog_amount,
        )?;
        self.gpu.release_target(layer);
        stats.layers_drawn += 1;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn default_camera_maps_the_z0_plane_one_to_one() {
        let scene = Scene::new(400, 200, mz_time::FrameRate::FPS_30, 1000);
        let cam = Camera::for_scene(&scene, 0, 0.0, true).unwrap();
        // A point on z = 0 lands where a 2D renderer would put it.
        let p = cam.to_camera([300.0, 50.0, 0.0]);
        let sx = cam.centre.0 + cam.zoom * p[0] / p[2];
        let sy = cam.centre.1 + cam.zoom * p[1] / p[2];
        assert!(
            (sx - 300.0).abs() < 1e-3 && (sy - 50.0).abs() < 1e-3,
            "{sx} {sy}"
        );
        // Farther points shrink toward the centre.
        let q = cam.to_camera([300.0, 50.0, 500.0]);
        let qx = cam.centre.0 + cam.zoom * q[0] / q[2];
        assert!(qx < 300.0 && qx > 200.0, "{qx}");
    }

    #[test]
    fn rotation_tilts_about_the_right_axes() {
        let r = rotation(90.0, 0.0, 0.0);
        let y = apply(&r, [0.0, 1.0, 0.0]);
        assert!(y[1].abs() < 1e-6 && (y[2] - 1.0).abs() < 1e-6, "{y:?}");
        let r = rotation(0.0, 0.0, 90.0);
        let x = apply(&r, [1.0, 0.0, 0.0]);
        assert!((x[1] - 1.0).abs() < 1e-6, "{x:?}");
    }
}
