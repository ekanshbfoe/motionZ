//! Element geometry → lyon path, evaluated at a time.

use std::collections::BTreeMap;

use lyon::math::{point, Box2D};
use lyon::path::builder::BorderRadii;
use lyon::path::{Path, Winding};
use mz_model::content::{Contour, Geometry};
use mz_model::effect::Param;
use mz_model::EvalCtx;

/// `path` as editable contours (pen-tool points): lines become corners, curves become handles.
/// Holes keep their reversed winding, so the result fills like the original.
pub fn to_contours(path: &Path) -> Vec<Contour> {
    use lyon::path::Event;
    use mz_model::content::PathPoint;
    use mz_model::{Track, Vec2};
    let v = |p: lyon::math::Point| Vec2::new(p.x, p.y);
    let corner = |p| PathPoint {
        pos: Track::fixed(v(p)),
        handle_in: None,
        handle_out: None,
    };
    let mut out = Vec::new();
    let mut points: Vec<PathPoint> = Vec::new();
    // Gives the last point an outgoing handle and adds `to` with an incoming one.
    let curve = |points: &mut Vec<PathPoint>,
                 from: lyon::math::Point,
                 c1: lyon::math::Point,
                 c2: lyon::math::Point,
                 to: lyon::math::Point| {
        if let Some(last) = points.last_mut() {
            last.handle_out = Some(Track::fixed(v((c1 - from).to_point())));
        }
        points.push(PathPoint {
            pos: Track::fixed(v(to)),
            handle_in: Some(Track::fixed(v((c2 - to).to_point()))),
            handle_out: None,
        });
    };
    for e in path.iter() {
        match e {
            Event::Begin { at } => points = vec![corner(at)],
            Event::Line { to, .. } => points.push(corner(to)),
            Event::Quadratic { from, ctrl, to } => {
                // The same curve as a cubic.
                let c1 = from + (ctrl - from) * (2.0 / 3.0);
                let c2 = to + (ctrl - to) * (2.0 / 3.0);
                curve(&mut points, from, c1, c2, to);
            }
            Event::Cubic {
                from,
                ctrl1,
                ctrl2,
                to,
            } => curve(&mut points, from, ctrl1, ctrl2, to),
            Event::End { close, first, last } => {
                // A closing point on top of the first merges into it.
                if close && points.len() > 1 && (last - first).length() < 1e-3 {
                    let end = points.pop().unwrap();
                    points[0].handle_in = end.handle_in;
                }
                out.push(Contour {
                    closed: close,
                    hole: false,
                    points: std::mem::take(&mut points),
                });
            }
        }
    }
    out
}

/// A parametric shape's number values and box size (`size`, 200 × 200 when unset) at `ctx`.
pub fn parametric_values(
    params: &BTreeMap<String, Param>,
    ctx: EvalCtx,
) -> (BTreeMap<String, f32>, f32, f32) {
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
    (values, w, h)
}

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
            let (values, w, h) = parametric_values(params, ctx);
            (def.path(w, h, &values), def.even_odd)
        }
        Geometry::Path { contours } => (
            contours_path(contours, ctx),
            contours.iter().any(|c| c.hole),
        ),
        Geometry::Morph { from, to, amount } => {
            let t = amount.sample(ctx).clamp(0.0, 1.0);
            let (a, ea) = geometry_path(from, ctx);
            let (b, eb) = geometry_path(to, ctx);
            if t <= 0.0 {
                return (a, ea);
            }
            if t >= 1.0 {
                return (b, eb);
            }
            (morph(&a, &b, t), if t < 0.5 { ea } else { eb })
        }
    }
}

/// Points per contour when morphing.
const MORPH_POINTS: usize = 160;

/// Closed polylines of a path's contours, flattened.
fn polylines(path: &Path) -> Vec<Vec<[f32; 2]>> {
    use lyon::path::iterator::PathIterator;
    use lyon::path::Event;
    let mut out: Vec<Vec<[f32; 2]>> = Vec::new();
    for e in path.iter().flattened(0.25) {
        match e {
            Event::Begin { at } => out.push(vec![[at.x, at.y]]),
            Event::Line { to, .. } => {
                if let Some(c) = out.last_mut() {
                    c.push([to.x, to.y]);
                }
            }
            _ => {}
        }
    }
    out.retain(|c| c.len() >= 2);
    out
}

/// `n` points evenly spaced along a closed polyline.
fn resample(c: &[[f32; 2]], n: usize) -> Vec<[f32; 2]> {
    let seg = |i: usize| {
        let (a, b) = (c[i], c[(i + 1) % c.len()]);
        ((b[0] - a[0]).hypot(b[1] - a[1]), a, b)
    };
    let total: f32 = (0..c.len()).map(|i| seg(i).0).sum();
    if total <= 0.0 {
        return vec![c[0]; n];
    }
    let mut out = Vec::with_capacity(n);
    let (mut i, mut walked) = (0, 0.0);
    for k in 0..n {
        let want = total * k as f32 / n as f32;
        while i < c.len() - 1 && walked + seg(i).0 < want {
            walked += seg(i).0;
            i += 1;
        }
        let (len, a, b) = seg(i);
        let u = if len > 0.0 {
            ((want - walked) / len).clamp(0.0, 1.0)
        } else {
            0.0
        };
        out.push([a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u]);
    }
    out
}

fn centroid(c: &[[f32; 2]]) -> [f32; 2] {
    let n = c.len().max(1) as f32;
    let s = c.iter().fold([0.0, 0.0], |s, p| [s[0] + p[0], s[1] + p[1]]);
    [s[0] / n, s[1] / n]
}

/// Blends two paths: contours pair up in order (an unmatched one grows from or shrinks to its
/// centre); each pair is resampled to the same number of points, and `b` is turned (and if
/// needed reversed) so its points line up with `a`'s before blending.
fn morph(a: &Path, b: &Path, t: f32) -> Path {
    let (ca, cb) = (polylines(a), polylines(b));
    let mut out = Path::builder();
    for i in 0..ca.len().max(cb.len()) {
        let (pa, pb) = match (ca.get(i), cb.get(i)) {
            (Some(x), Some(y)) => (resample(x, MORPH_POINTS), resample(y, MORPH_POINTS)),
            (Some(x), None) => {
                let r = resample(x, MORPH_POINTS);
                let c = centroid(&r);
                (r, vec![c; MORPH_POINTS])
            }
            (None, Some(y)) => {
                let r = resample(y, MORPH_POINTS);
                let c = centroid(&r);
                (vec![c; MORPH_POINTS], r)
            }
            (None, None) => continue,
        };
        let n = MORPH_POINTS;
        let cost = |pb: &[[f32; 2]], off: usize| -> f32 {
            (0..n)
                .step_by(4)
                .map(|k| {
                    let (p, q) = (pa[k], pb[(k + off) % n]);
                    (p[0] - q[0]).powi(2) + (p[1] - q[1]).powi(2)
                })
                .sum()
        };
        let reversed: Vec<[f32; 2]> = pb.iter().rev().copied().collect();
        let mut best = (f32::MAX, 0, false);
        for off in 0..n {
            for (rev, cand) in [(false, &pb), (true, &reversed)] {
                let c = cost(cand, off);
                if c < best.0 {
                    best = (c, off, rev);
                }
            }
        }
        let pb = if best.2 { reversed } else { pb };
        for k in 0..n {
            let (p, q) = (pa[k], pb[(k + best.1) % n]);
            let at = point(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t);
            if k == 0 {
                out.begin(at);
            } else {
                out.line_to(at);
            }
        }
        out.close();
    }
    out.build()
}

#[cfg(test)]
mod morph_tests {
    use super::*;
    use mz_model::{Keyframe, Track, Vec2};

    #[test]
    fn morph_runs_from_one_shape_to_the_other() {
        let rect = Geometry::Rect {
            size: Track::fixed(Vec2::new(100.0, 100.0)),
            radius: Track::fixed(0.0),
        };
        let ellipse = Geometry::Ellipse {
            size: Track::fixed(Vec2::new(40.0, 40.0)),
        };
        let m = Geometry::Morph {
            from: Box::new(rect),
            to: Box::new(ellipse),
            amount: Track::keyed(vec![Keyframe::new(0.0, 0.0), Keyframe::new(1.0, 1.0)]),
        };
        let size = |p: f64| {
            let b = crate::path_bounds(&geometry_path(&m, EvalCtx::new(p, 0.0)).0).unwrap();
            b[2] - b[0]
        };
        assert!((size(0.0) - 100.0).abs() < 0.5);
        assert!((size(1.0) - 40.0).abs() < 0.5);
        let mid = size(0.5);
        assert!(mid > 60.0 && mid < 80.0, "{mid}");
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
    fn shapes_become_editable_paths_that_fill_the_same() {
        let ctx = EvalCtx::new(0.0, 0.0);
        for id in ["star", "heart", "ring", "check", "drop"] {
            let def = crate::shapes::get(id).unwrap();
            let path = def.path(100.0, 100.0, &BTreeMap::new());
            let contours = to_contours(&path);
            assert!(contours.iter().all(|c| c.closed), "{id}");
            let (back, _) = geometry_path(&Geometry::Path { contours }, ctx);
            let (a, b) = (
                fill(&path, def.even_odd, 0.05).area(),
                fill(&back, def.even_odd, 0.05).area(),
            );
            assert!((a - b).abs() < a * 0.01, "{id}: {a} vs {b}");
        }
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
