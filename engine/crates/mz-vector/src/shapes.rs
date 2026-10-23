//! The parametric shape library. Every shape is built in a `w × h` box centred on the origin
//! from a few numeric parameters (all animatable as `Param::Float`). The designs are motionZ's own.

use std::collections::BTreeMap;
use std::f32::consts::{FRAC_PI_2, PI, TAU};

use lyon::math::{point, Point};
use lyon::path::{Path, Winding};

/// A parameter of a parametric shape.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ShapeParam {
    pub name: &'static str,
    pub default: f32,
    pub min: f32,
    pub max: f32,
}

const fn p(name: &'static str, default: f32, min: f32, max: f32) -> ShapeParam {
    ShapeParam {
        name,
        default,
        min,
        max,
    }
}

/// A shape in the library.
pub struct ShapeDef {
    pub id: &'static str,
    pub label: &'static str,
    pub params: &'static [ShapeParam],
    /// Whether contours should be filled even-odd (shapes with holes).
    pub even_odd: bool,
    build: BuildFn,
}

/// Builds a shape's path in a `w × h` box from its parameter values.
type BuildFn = fn(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path;

impl ShapeDef {
    /// Builds the path; missing parameters use defaults, all values are clamped to their ranges.
    pub fn path(&self, w: f32, h: f32, values: &BTreeMap<String, f32>) -> Path {
        let get = |name: &str| -> f32 {
            let def = self.params.iter().find(|q| q.name == name);
            let raw = values
                .get(name)
                .copied()
                .or(def.map(|d| d.default))
                .unwrap_or(0.0);
            def.map_or(raw, |d| raw.clamp(d.min, d.max))
        };
        (self.build)(w.max(0.0), h.max(0.0), &get)
    }
}

fn ellipse_pt(cx: f32, cy: f32, rx: f32, ry: f32, a: f32) -> Point {
    point(cx + rx * a.cos(), cy + ry * a.sin())
}

/// A closed polygon through `pts`, with corners rounded by `round` (0..1 of the shorter adjacent edge / 2).
fn rounded_polygon(pts: &[Point], round: f32) -> Path {
    let mut b = Path::builder();
    let n = pts.len();
    if n < 3 {
        return b.build();
    }
    if round <= 0.0 {
        b.begin(pts[0]);
        for q in &pts[1..] {
            b.line_to(*q);
        }
        b.close();
        return b.build();
    }
    for i in 0..n {
        let (prev, cur, next) = (pts[(i + n - 1) % n], pts[i], pts[(i + 1) % n]);
        let d1 = (prev - cur).length();
        let d2 = (next - cur).length();
        let r = round.clamp(0.0, 1.0) * d1.min(d2) / 2.0;
        let a = cur + (prev - cur).normalize() * r;
        let c = cur + (next - cur).normalize() * r;
        if i == 0 {
            b.begin(a);
        } else {
            b.line_to(a);
        }
        b.quadratic_bezier_to(cur, c);
    }
    b.close();
    b.build()
}

fn regular(sides: usize, rx: f32, ry: f32, rotation: f32) -> Vec<Point> {
    (0..sides)
        .map(|i| {
            ellipse_pt(
                0.0,
                0.0,
                rx,
                ry,
                -FRAC_PI_2 + rotation + TAU * i as f32 / sides as f32,
            )
        })
        .collect()
}

fn star_points(points: usize, rx: f32, ry: f32, inner: f32) -> Vec<Point> {
    (0..points * 2)
        .map(|i| {
            let k = if i % 2 == 0 { 1.0 } else { inner };
            ellipse_pt(
                0.0,
                0.0,
                rx * k,
                ry * k,
                -FRAC_PI_2 + PI * i as f32 / points as f32,
            )
        })
        .collect()
}

fn polygon(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    rounded_polygon(
        &regular(
            v("sides").round() as usize,
            w / 2.0,
            h / 2.0,
            v("rotation").to_radians(),
        ),
        v("roundness"),
    )
}

fn star(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    rounded_polygon(
        &star_points(v("points").round() as usize, w / 2.0, h / 2.0, v("inner")),
        v("roundness"),
    )
}

fn triangle(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let apex = (v("apex") - 0.5) * w;
    rounded_polygon(
        &[
            point(apex, -h / 2.0),
            point(w / 2.0, h / 2.0),
            point(-w / 2.0, h / 2.0),
        ],
        v("roundness"),
    )
}

fn diamond(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    rounded_polygon(
        &[
            point(0.0, -h / 2.0),
            point(w / 2.0, 0.0),
            point(0.0, h / 2.0),
            point(-w / 2.0, 0.0),
        ],
        v("roundness"),
    )
}

fn cross(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let t = v("thickness");
    let (x, y) = (w * t / 2.0, h * t / 2.0);
    let (hw, hh) = (w / 2.0, h / 2.0);
    let pts = [
        point(-x, -hh),
        point(x, -hh),
        point(x, -y),
        point(hw, -y),
        point(hw, y),
        point(x, y),
        point(x, hh),
        point(-x, hh),
        point(-x, y),
        point(-hw, y),
        point(-hw, -y),
        point(-x, -y),
    ];
    rounded_polygon(&pts, v("roundness"))
}

fn arrow(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let (hw, hh) = (w / 2.0, h / 2.0);
    let head = w * v("head");
    let shaft = h * v("shaft") / 2.0;
    let pts = [
        point(-hw, -shaft),
        point(hw - head, -shaft),
        point(hw - head, -hh),
        point(hw, 0.0),
        point(hw - head, hh),
        point(hw - head, shaft),
        point(-hw, shaft),
    ];
    rounded_polygon(&pts, v("roundness"))
}

fn ring(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let mut b = Path::builder();
    let r = lyon::math::vector(w / 2.0, h / 2.0);
    b.add_ellipse(
        point(0.0, 0.0),
        r,
        lyon::math::Angle::radians(0.0),
        Winding::Positive,
    );
    let k = v("inner");
    b.add_ellipse(
        point(0.0, 0.0),
        r * k,
        lyon::math::Angle::radians(0.0),
        Winding::Negative,
    );
    b.build()
}

fn arc(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // A thick arc (pie when inner = 0) from `start` sweeping `sweep` degrees.
    let (rx, ry, k) = (w / 2.0, h / 2.0, v("inner"));
    let (a0, sweep) = (v("start").to_radians() - FRAC_PI_2, v("sweep").to_radians());
    let steps = ((sweep.abs() / TAU) * 96.0).ceil().max(2.0) as usize;
    let mut b = Path::builder();
    b.begin(ellipse_pt(0.0, 0.0, rx, ry, a0));
    for i in 1..=steps {
        b.line_to(ellipse_pt(
            0.0,
            0.0,
            rx,
            ry,
            a0 + sweep * i as f32 / steps as f32,
        ));
    }
    if k <= 0.001 {
        b.line_to(point(0.0, 0.0));
    } else {
        for i in (0..=steps).rev() {
            b.line_to(ellipse_pt(
                0.0,
                0.0,
                rx * k,
                ry * k,
                a0 + sweep * i as f32 / steps as f32,
            ));
        }
    }
    b.close();
    b.build()
}

fn heart(w: f32, h: f32, _v: &dyn Fn(&str) -> f32) -> Path {
    let (sx, sy) = (w / 2.0, h / 2.0);
    let q = |x: f32, y: f32| point(x * sx, y * sy);
    let mut b = Path::builder();
    b.begin(q(0.0, -0.45));
    b.cubic_bezier_to(q(0.25, -1.05), q(1.15, -0.75), q(0.95, -0.1));
    b.cubic_bezier_to(q(0.8, 0.35), q(0.2, 0.65), q(0.0, 1.0));
    b.cubic_bezier_to(q(-0.2, 0.65), q(-0.8, 0.35), q(-0.95, -0.1));
    b.cubic_bezier_to(q(-1.15, -0.75), q(-0.25, -1.05), q(0.0, -0.45));
    b.close();
    b.build()
}

fn capsule(w: f32, h: f32, _v: &dyn Fn(&str) -> f32) -> Path {
    let r = w.min(h) / 2.0;
    let mut b = Path::builder();
    b.add_rounded_rectangle(
        &lyon::math::Box2D::new(point(-w / 2.0, -h / 2.0), point(w / 2.0, h / 2.0)),
        &lyon::path::builder::BorderRadii::new(r),
        Winding::Positive,
    );
    b.build()
}

fn bubble(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // A rounded box with a tail at the bottom; `tail` positions it along the bottom edge.
    let body = h * 0.8;
    let (hw, top, bottom) = (w / 2.0, -h / 2.0, -h / 2.0 + body);
    let r = v("roundness").clamp(0.0, 1.0) * w.min(body) * 0.3;
    let tx = (v("tail") - 0.5) * (w - 2.0 * r).max(0.0);
    let tw = (w * 0.12).min(hw);
    let mut b = Path::builder();
    b.begin(point(-hw + r, top));
    b.line_to(point(hw - r, top));
    b.quadratic_bezier_to(point(hw, top), point(hw, top + r));
    b.line_to(point(hw, bottom - r));
    b.quadratic_bezier_to(point(hw, bottom), point(hw - r, bottom));
    b.line_to(point(tx + tw, bottom));
    b.line_to(point(tx - tw * 0.4, h / 2.0));
    b.line_to(point(tx - tw, bottom));
    b.line_to(point(-hw + r, bottom));
    b.quadratic_bezier_to(point(-hw, bottom), point(-hw, bottom - r));
    b.line_to(point(-hw, top + r));
    b.quadratic_bezier_to(point(-hw, top), point(-hw + r, top));
    b.close();
    b.build()
}

fn gear(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let teeth = v("teeth").round() as usize;
    let depth = v("depth");
    let (rx, ry) = (w / 2.0, h / 2.0);
    let mut pts = Vec::with_capacity(teeth * 4);
    for i in 0..teeth {
        let a = TAU * i as f32 / teeth as f32 - FRAC_PI_2;
        let step = TAU / teeth as f32;
        for (frac, k) in [
            (0.0, 1.0 - depth),
            (0.15, 1.0),
            (0.45, 1.0),
            (0.6, 1.0 - depth),
        ] {
            pts.push(ellipse_pt(0.0, 0.0, rx * k, ry * k, a + step * frac));
        }
    }
    let mut b = Path::builder();
    if let Some(first) = pts.first() {
        b.begin(*first);
        for q in &pts[1..] {
            b.line_to(*q);
        }
        b.close();
    }
    let hole = v("hole");
    if hole > 0.0 {
        b.add_ellipse(
            point(0.0, 0.0),
            lyon::math::vector(rx * hole, ry * hole),
            lyon::math::Angle::radians(0.0),
            Winding::Negative,
        );
    }
    b.build()
}

fn crescent(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // Unit circles C1 at (0, 0) and C2 at (o, 0) intersect at x = o/2. The crescent is C1's outer
    // arc on the far side joined to C2's arc back between the two intersection points.
    let o = (v("offset") * 2.0).clamp(0.1, 1.9);
    let y = (1.0 - (o / 2.0).powi(2)).sqrt();
    let a_top = (-y).atan2(o / 2.0);
    let a_bot = y.atan2(o / 2.0);
    let (sx, sy) = (w / 2.0, h / 2.0);
    let steps = 64;
    let mut b = Path::builder();
    // C1 from the bottom intersection, round the left, to the top intersection.
    let span = TAU - (a_bot - a_top);
    for i in 0..=steps {
        let a = a_bot + span * i as f32 / steps as f32;
        let q = point(a.cos() * sx, a.sin() * sy);
        if i == 0 {
            b.begin(q);
        } else {
            b.line_to(q);
        }
    }
    // C2 from the top intersection back to the bottom one, along its left side.
    let c_top = (-y).atan2(o / 2.0 - o);
    let c_bot = y.atan2(o / 2.0 - o);
    let c_span = (c_bot - c_top).rem_euclid(TAU) - TAU;
    for i in 1..steps {
        let a = c_top + c_span * i as f32 / steps as f32;
        b.line_to(point((o + a.cos()) * sx, a.sin() * sy));
    }
    b.close();
    b.build()
}

fn burst(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // Many short spikes: a badge / explosion outline.
    rounded_polygon(
        &star_points(v("spikes").round() as usize, w / 2.0, h / 2.0, v("inner")),
        0.0,
    )
}

fn line(w: f32, _h: f32, _v: &dyn Fn(&str) -> f32) -> Path {
    let mut b = Path::builder();
    b.begin(point(-w / 2.0, 0.0));
    b.line_to(point(w / 2.0, 0.0));
    b.end(false);
    b.build()
}

fn wave(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // An open sine wave across the box (for strokes).
    let cycles = v("cycles");
    let steps = (cycles * 24.0).ceil().max(8.0) as usize;
    let mut b = Path::builder();
    for i in 0..=steps {
        let t = i as f32 / steps as f32;
        let q = point(-w / 2.0 + w * t, (TAU * cycles * t).sin() * h / 2.0);
        if i == 0 {
            b.begin(q);
        } else {
            b.line_to(q);
        }
    }
    b.end(false);
    b.build()
}

pub static LIBRARY: &[ShapeDef] = &[
    ShapeDef {
        id: "polygon",
        label: "Polygon",
        params: &[
            p("sides", 6.0, 3.0, 64.0),
            p("roundness", 0.0, 0.0, 1.0),
            p("rotation", 0.0, -360.0, 360.0),
        ],
        even_odd: false,
        build: polygon,
    },
    ShapeDef {
        id: "star",
        label: "Star",
        params: &[
            p("points", 5.0, 3.0, 64.0),
            p("inner", 0.45, 0.05, 1.0),
            p("roundness", 0.0, 0.0, 1.0),
        ],
        even_odd: false,
        build: star,
    },
    ShapeDef {
        id: "triangle",
        label: "Triangle",
        params: &[p("apex", 0.5, 0.0, 1.0), p("roundness", 0.0, 0.0, 1.0)],
        even_odd: false,
        build: triangle,
    },
    ShapeDef {
        id: "diamond",
        label: "Diamond",
        params: &[p("roundness", 0.0, 0.0, 1.0)],
        even_odd: false,
        build: diamond,
    },
    ShapeDef {
        id: "cross",
        label: "Cross",
        params: &[
            p("thickness", 0.33, 0.05, 0.95),
            p("roundness", 0.0, 0.0, 1.0),
        ],
        even_odd: false,
        build: cross,
    },
    ShapeDef {
        id: "arrow",
        label: "Arrow",
        params: &[
            p("head", 0.4, 0.05, 0.95),
            p("shaft", 0.4, 0.05, 1.0),
            p("roundness", 0.0, 0.0, 1.0),
        ],
        even_odd: false,
        build: arrow,
    },
    ShapeDef {
        id: "ring",
        label: "Ring",
        params: &[p("inner", 0.6, 0.0, 0.98)],
        even_odd: true,
        build: ring,
    },
    ShapeDef {
        id: "arc",
        label: "Arc",
        params: &[
            p("start", 0.0, -360.0, 360.0),
            p("sweep", 270.0, -360.0, 360.0),
            p("inner", 0.6, 0.0, 0.98),
        ],
        even_odd: false,
        build: arc,
    },
    ShapeDef {
        id: "heart",
        label: "Heart",
        params: &[],
        even_odd: false,
        build: heart,
    },
    ShapeDef {
        id: "capsule",
        label: "Capsule",
        params: &[],
        even_odd: false,
        build: capsule,
    },
    ShapeDef {
        id: "bubble",
        label: "Speech bubble",
        params: &[p("tail", 0.3, 0.0, 1.0), p("roundness", 0.5, 0.0, 1.0)],
        even_odd: false,
        build: bubble,
    },
    ShapeDef {
        id: "gear",
        label: "Gear",
        params: &[
            p("teeth", 10.0, 4.0, 48.0),
            p("depth", 0.18, 0.02, 0.6),
            p("hole", 0.3, 0.0, 0.9),
        ],
        even_odd: true,
        build: gear,
    },
    ShapeDef {
        id: "crescent",
        label: "Crescent",
        params: &[p("offset", 0.3, 0.05, 0.9)],
        even_odd: false,
        build: crescent,
    },
    ShapeDef {
        id: "burst",
        label: "Burst",
        params: &[p("spikes", 16.0, 6.0, 64.0), p("inner", 0.8, 0.3, 0.98)],
        even_odd: false,
        build: burst,
    },
    ShapeDef {
        id: "line",
        label: "Line",
        params: &[],
        even_odd: false,
        build: line,
    },
    ShapeDef {
        id: "wave",
        label: "Wave",
        params: &[p("cycles", 2.0, 0.25, 20.0)],
        even_odd: false,
        build: wave,
    },
];

pub fn get(id: &str) -> Option<&'static ShapeDef> {
    LIBRARY.iter().find(|s| s.id == id)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::tess::{fill, stroke, StrokeStyle};
    use mz_model::paint::{LineCap, LineJoin};

    #[test]
    fn every_shape_builds_inside_its_box() {
        for def in LIBRARY {
            let path = def.path(200.0, 100.0, &BTreeMap::new());
            let r = lyon::algorithms::aabb::bounding_box(path.iter());
            assert!(
                r.min.x >= -100.5 && r.max.x <= 100.5 && r.min.y >= -50.5 && r.max.y <= 50.5,
                "{} out of bounds: {r:?}",
                def.id
            );
            let mesh = if matches!(def.id, "line" | "wave") {
                stroke(
                    &path,
                    StrokeStyle {
                        width: 4.0,
                        cap: LineCap::Round,
                        join: LineJoin::Round,
                        miter_limit: 4.0,
                    },
                    0.2,
                )
            } else {
                fill(&path, def.even_odd, 0.2)
            };
            assert!(!mesh.is_empty(), "{} produced no triangles", def.id);
        }
    }

    #[test]
    fn crescent_is_thinner_with_less_offset() {
        let c = get("crescent").unwrap();
        let area = |o: f32| {
            fill(
                &c.path(100.0, 100.0, &BTreeMap::from([("offset".to_string(), o)])),
                false,
                0.05,
            )
            .area()
        };
        let full = std::f32::consts::PI * 2500.0;
        assert!(
            area(0.1) < area(0.5) && area(0.5) < area(0.9) && area(0.9) < full,
            "{} {} {}",
            area(0.1),
            area(0.5),
            area(0.9)
        );
    }

    #[test]
    fn areas_behave() {
        let hex = fill(
            &get("polygon").unwrap().path(100.0, 100.0, &BTreeMap::new()),
            false,
            0.05,
        );
        // Regular hexagon with circumradius 50: (3√3/2)·r².
        assert!(
            (hex.area() - 1.5 * 3f32.sqrt() * 2500.0).abs() < 5.0,
            "{}",
            hex.area()
        );
        let ring = get("ring").unwrap();
        let thin = fill(
            &ring.path(100.0, 100.0, &BTreeMap::from([("inner".to_string(), 0.9)])),
            true,
            0.05,
        )
        .area();
        let thick = fill(
            &ring.path(100.0, 100.0, &BTreeMap::from([("inner".to_string(), 0.2)])),
            true,
            0.05,
        )
        .area();
        assert!(thin < thick);
        // Parameters are clamped to their ranges.
        let a = fill(
            &get("star").unwrap().path(
                100.0,
                100.0,
                &BTreeMap::from([("points".to_string(), 1000.0)]),
            ),
            false,
            0.1,
        );
        assert!(!a.is_empty());
    }
}
