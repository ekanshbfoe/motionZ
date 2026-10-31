//! Gold effects that place the layer: Move Along Path (three versions) and Parenting Helper.
//! They run where world transforms are worked out ([`crate::layout`]).

use mz_model::transform::TransformValue;
use mz_model::{Affine2, Element, EvalCtx, Vec2};

use super::{find, values, Params};

pub(crate) const MOVE_ALONG_PATH: [&str; 3] = [
    "com.alightcreative.effect.movealongpath",
    "com.alightcreative.effect.movealongpath2",
    "com.alightcreative.effect.movealongpath3",
];
pub(crate) const PARENT_HELPER: &str = "com.alightcreative.effects.parenthelper";

/// Move Along Path's settings.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct MoveAlong {
    pub(crate) progress: f32,
    /// Orientation, degrees added to the layer's rotation.
    pub(crate) angle: f32,
    /// Turn with the path.
    pub(crate) tangent: bool,
    /// Towards the inside of the path (negative: outside), path px.
    pub(crate) inset: f32,
    pub(crate) offset: Vec2,
}

impl MoveAlong {
    pub(crate) fn of(el: &Element, ctx: EvalCtx) -> Option<MoveAlong> {
        let inst = MOVE_ALONG_PATH.iter().find_map(|id| find(el, id))?;
        let v = values(inst, ctx);
        let p = Params(&v);
        let [ox, oy] = p.v2("offset", [0.0, 0.0]);
        Some(MoveAlong {
            progress: p.f("progress", 0.0),
            angle: p.f("angle", 0.0),
            tangent: p.b("tangent", true),
            inset: p.f("inset", 0.0),
            offset: Vec2::new(ox, oy),
        })
    }

    /// Places `local` on `path` (in the path layer's own px, `to_scene` mapping them to the
    /// scene): position and rotation change; false when the path has no length.
    pub(crate) fn place(
        &self,
        path: &mz_vector::Path,
        to_scene: Affine2,
        local: &mut TransformValue,
    ) -> bool {
        let Some((pt, d)) = mz_vector::strokeops::point_along(path, self.progress.clamp(0.0, 1.0))
        else {
            return false;
        };
        // The inside is towards the middle of the path's bounds.
        let mut n = Vec2::new(-d[1], d[0]);
        if let Some(b) = mz_vector::path_bounds(path) {
            let c = Vec2::new((b[0] + b[2]) / 2.0, (b[1] + b[3]) / 2.0);
            if n.x * (c.x - pt[0]) + n.y * (c.y - pt[1]) < 0.0 {
                n = Vec2::new(-n.x, -n.y);
            }
        }
        let len = n.x.hypot(n.y).max(1e-6);
        let at = Vec2::new(
            pt[0] + n.x / len * self.inset,
            pt[1] + n.y / len * self.inset,
        );
        let s = to_scene.apply(at);
        local.position.x = s.x + self.offset.x;
        local.position.y = s.y + self.offset.y;
        local.rotation += self.angle;
        if self.tangent {
            let m = to_scene;
            let (dx, dy) = (m.a * d[0] + m.c * d[1], m.b * d[0] + m.d * d[1]);
            local.rotation += dy.atan2(dx).to_degrees();
        }
        true
    }
}

/// Parenting Helper: the child's world matrix when its parent's matrix is `parent` and the
/// parent's anchor sits at `pivot` (scene px); `None` without the effect.
pub(crate) fn parented(
    el: &Element,
    ctx: EvalCtx,
    local: &TransformValue,
    parent: Affine2,
    pivot: Vec2,
) -> Option<Affine2> {
    let inst = find(el, PARENT_HELPER)?;
    let v = values(inst, ctx);
    let p = Params(&v);
    // The parent's turn and scale (no skew assumed).
    let turn = parent.b.atan2(parent.a).to_degrees();
    let sx = parent.a.hypot(parent.b);
    let sy = if sx > 1e-9 {
        parent.determinant() / sx
    } else {
        0.0
    };
    let (scale_w, turn_w) = (p.f("scaleWeight", 1.0), p.f("rotateWeight", 1.0));
    let (sx, sy) = match p.i("scaleMode", 0) {
        1 => (1.0, 1.0),
        2 => (1.0 + (sx - 1.0) * scale_w, 1.0 + (sy - 1.0) * scale_w),
        _ => (sx, sy),
    };
    let mut turn = match p.i("rotateMode", 0) {
        1 => 0.0,
        2 => turn * turn_w,
        _ => turn,
    };
    let l = Vec2::new(local.position.x, local.position.y);
    let mut at = parent.apply(l);
    let auto = p.i("autoRotate", 0);
    if auto != 0 {
        // Face along the line from the parent: X or Y axis outwards, moved along it by Radius
        // Adjust.
        let d = Vec2::new(at.x - pivot.x, at.y - pivot.y);
        let len = d.x.hypot(d.y);
        if len > 1e-6 {
            let out = d.y.atan2(d.x).to_degrees();
            turn = if auto == 1 { out } else { out - 90.0 };
            let r = p.f("radiusAdjust", 0.0);
            at = Vec2::new(at.x + d.x / len * r, at.y + d.y / len * r);
        }
    }
    Some(
        Affine2::translate(at.x, at.y)
            .then_after(Affine2::rotate_deg(turn))
            .then_after(Affine2::scale(sx, sy))
            .then_after(Affine2::translate(-l.x, -l.y))
            .then_after(local.matrix()),
    )
}
