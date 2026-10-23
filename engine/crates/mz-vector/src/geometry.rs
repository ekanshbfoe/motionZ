//! Element geometry → lyon path, evaluated at a time.

use std::collections::BTreeMap;

use lyon::math::{point, Box2D};
use lyon::path::builder::BorderRadii;
use lyon::path::{Path, Winding};
use mz_model::content::{Contour, Geometry};
use mz_model::effect::Param;
use mz_model::EvalCtx;

/// The element-local path of `g` at `ctx`, and whether it fills even-odd.
pub fn geometry_path(g: &Geometry, ctx: EvalCtx) -> (Path, bool) {
    match g {
        Geometry::Rect { size, radius } => {
            let s = size.sample(ctx);
            let r = radius.sample(ctx).clamp(0.0, s.x.min(s.y).abs() / 2.0);
            let mut b = Path::builder();
            let rect = Box2D::new(point(-s.x / 2.0, -s.y / 2.0), point(s.x / 2.0, s.y / 2.0));
            if r > 0.0 {
                b.add_rounded_rectangle(&rect, &BorderRadii::new(r), Winding::Positive);
            } else {
                b.add_rectangle(&rect, Winding::Positive);
            }
            (b.build(), false)
        }
        Geometry::Ellipse { size } => {
            let s = size.sample(ctx);
            let mut b = Path::builder();
            b.add_ellipse(
                point(0.0, 0.0),
                lyon::math::vector(s.x / 2.0, s.y / 2.0),
                lyon::math::Angle::radians(0.0),
                Winding::Positive,
            );
            (b.build(), false)
        }
        Geometry::Parametric { shape, params } => {
            let Some(def) = crate::shapes::get(shape) else {
                return (Path::new(), false);
            };
            let mut values = BTreeMap::new();
            let (mut w, mut h) = (200.0, 200.0);
            for (k, v) in params {
                if let Param::Float(t) = v {
                    values.insert(k.clone(), t.sample(ctx));
                } else if let (Param::Vec2(t), "size") = (v, k.as_str()) {
                    let s = t.sample(ctx);
                    (w, h) = (s.x, s.y);
                }
            }
            (def.path(w, h, &values), def.even_odd)
        }
        Geometry::Path { contours } => (
            contours_path(contours, ctx),
            contours.iter().any(|c| c.hole),
        ),
    }
}

/// Free paths: handles are offsets from their point; a missing handle is a sharp corner.
fn contours_path(contours: &[Contour], ctx: EvalCtx) -> Path {
    let mut b = Path::builder();
    for c in contours {
        let pts: Vec<_> = c
            .points
            .iter()
            .map(|p| {
                let pos = p.pos.sample(ctx);
                let hin = p.handle_in.as_ref().map(|h| h.sample(ctx));
                let hout = p.handle_out.as_ref().map(|h| h.sample(ctx));
                (pos, hin, hout)
            })
            .collect();
        if pts.is_empty() {
            continue;
        }
        let n = pts.len();
        b.begin(point(pts[0].0.x, pts[0].0.y));
        let segs = if c.closed { n } else { n - 1 };
        for i in 0..segs {
            let (a, _, aout) = pts[i];
            let (z, zin, _) = pts[(i + 1) % n];
            match (aout, zin) {
                (None, None) => b.line_to(point(z.x, z.y)),
                (o, iin) => {
                    let c1 = o.map_or(point(a.x, a.y), |h| point(a.x + h.x, a.y + h.y));
                    let c2 = iin.map_or(point(z.x, z.y), |h| point(z.x + h.x, z.y + h.y));
                    b.cubic_bezier_to(c1, c2, point(z.x, z.y))
                }
            };
        }
        b.end(c.closed);
    }
    b.build()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::tess::fill;
    use mz_model::content::PathPoint;
    use mz_model::{Track, Vec2};

    fn pt(x: f32, y: f32) -> PathPoint {
        PathPoint {
            pos: Track::fixed(Vec2::new(x, y)),
            handle_in: None,
            handle_out: None,
        }
    }

    #[test]
    fn rect_with_radius_loses_corner_area() {
        let ctx = EvalCtx::new(0.0, 0.0);
        let sharp = Geometry::Rect {
            size: Track::fixed(Vec2::new(100.0, 50.0)),
            radius: Track::fixed(0.0),
        };
        let round = Geometry::Rect {
            size: Track::fixed(Vec2::new(100.0, 50.0)),
            radius: Track::fixed(10.0),
        };
        let a = fill(&geometry_path(&sharp, ctx).0, false, 0.05).area();
        let b = fill(&geometry_path(&round, ctx).0, false, 0.05).area();
        assert!((a - 5000.0).abs() < 1e-2);
        assert!(
            (a - b - (400.0 - std::f32::consts::PI * 100.0)).abs() < 2.0,
            "{a} {b}"
        );
    }

    #[test]
    fn free_path_with_hole_and_curves() {
        let ctx = EvalCtx::new(0.0, 0.0);
        let outer = Contour {
            closed: true,
            hole: false,
            points: vec![
                pt(0.0, 0.0),
                pt(100.0, 0.0),
                pt(100.0, 100.0),
                pt(0.0, 100.0),
            ],
        };
        let hole = Contour {
            closed: true,
            hole: true,
            points: vec![
                pt(25.0, 25.0),
                pt(75.0, 25.0),
                pt(75.0, 75.0),
                pt(25.0, 75.0),
            ],
        };
        let g = Geometry::Path {
            contours: vec![outer, hole],
        };
        let (p, eo) = geometry_path(&g, ctx);
        assert!(eo);
        assert!((fill(&p, eo, 0.05).area() - 7500.0).abs() < 1.0);
        let mut curved = pt(50.0, 0.0);
        curved.handle_out = Some(Track::fixed(Vec2::new(30.0, -30.0)));
        let g = Geometry::Path {
            contours: vec![Contour {
                closed: true,
                hole: false,
                points: vec![pt(0.0, 0.0), curved, pt(100.0, 0.0)],
            }],
        };
        assert!(fill(&geometry_path(&g, ctx).0, false, 0.05).area() > 0.0);
    }
}
