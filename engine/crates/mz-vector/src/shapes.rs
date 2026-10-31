//! The parametric shape library. Every shape is built in a `w × h` box centred on the origin
//! from a few numeric parameters (all animatable as `Param::Float`). The designs are motionZ's own.

use std::collections::BTreeMap;
use std::f32::consts::{FRAC_PI_2, PI, TAU};

use lyon::math::{point, Point};
use lyon::path::{Path, Winding};

mod icons;

pub use icons::ICONS;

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
    /// The picker group: see [GROUPS].
    pub group: &'static str,
    /// Extra words the picker's search matches, space-separated.
    pub keywords: &'static str,
    pub params: &'static [ShapeParam],
    /// Whether contours should be filled even-odd (shapes with holes).
    pub even_odd: bool,
    /// An open line (drawn with a stroke, never filled).
    pub open: bool,
    /// Width over height when added: a ribbon is wide, a drop is tall.
    pub aspect: f32,
    build: Build,
}

/// The picker groups, in order.
pub const GROUPS: &[&str] = &[
    "basic", "arrows", "callouts", "symbols", "nature", "objects", "people", "decor",
];

/// Builds a shape's path in a `w × h` box from its parameter values.
type BuildFn = fn(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path;

enum Build {
    Fn(BuildFn),
    /// A picture shape: commands in a unit box centred on the origin (see `icons.rs`):
    /// 0 move x y, 1 line x y, 2 quad cx cy x y, 3 cubic c1x c1y c2x c2y x y, 4 close.
    Icon(&'static [f32]),
}

const fn shape(
    id: &'static str,
    label: &'static str,
    group: &'static str,
    keywords: &'static str,
    params: &'static [ShapeParam],
    build: BuildFn,
) -> ShapeDef {
    ShapeDef {
        id,
        label,
        group,
        keywords,
        params,
        even_odd: false,
        open: false,
        aspect: 1.0,
        build: Build::Fn(build),
    }
}

const fn icon(
    id: &'static str,
    label: &'static str,
    group: &'static str,
    keywords: &'static str,
    path: &'static [f32],
) -> ShapeDef {
    ShapeDef {
        id,
        label,
        group,
        keywords,
        params: &[],
        even_odd: false,
        open: false,
        aspect: 1.0,
        build: Build::Icon(path),
    }
}

impl ShapeDef {
    const fn even_odd(mut self) -> Self {
        self.even_odd = true;
        self
    }

    const fn open(mut self) -> Self {
        self.open = true;
        self
    }

    const fn aspect(mut self, aspect: f32) -> Self {
        self.aspect = aspect;
        self
    }

    /// The size to add the shape at, fitting `side` on its longer edge.
    pub fn size(&self, side: f32) -> (f32, f32) {
        if self.aspect >= 1.0 {
            (side, side / self.aspect)
        } else {
            (side * self.aspect, side)
        }
    }
}

impl ShapeDef {
    /// Builds the path; missing parameters use defaults, all values are clamped to their ranges.
    /// Parameter `name` from `values`, or its default, clamped to its range.
    pub fn value(&self, values: &BTreeMap<String, f32>, name: &str) -> f32 {
        let def = self.params.iter().find(|q| q.name == name);
        let raw = values
            .get(name)
            .copied()
            .or(def.map(|d| d.default))
            .unwrap_or(0.0);
        def.map_or(raw, |d| raw.clamp(d.min, d.max))
    }

    /// The dots that reshape this shape on the canvas (see [crate::handles]).
    pub fn handles(
        &self,
        w: f32,
        h: f32,
        values: &BTreeMap<String, f32>,
    ) -> Vec<crate::handles::Handle> {
        crate::handles::handles(self.id, w, h, &|name| self.value(values, name))
    }

    pub fn path(&self, w: f32, h: f32, values: &BTreeMap<String, f32>) -> Path {
        let get = |name: &str| self.value(values, name);
        match self.build {
            Build::Fn(f) => f(w.max(0.0), h.max(0.0), &get),
            Build::Icon(cmds) => icon_path(cmds, w.max(0.0), h.max(0.0)),
        }
    }
}

fn icon_path(cmds: &[f32], w: f32, h: f32) -> Path {
    let mut b = Path::builder();
    let q = |i: usize| point(cmds[i] * w, cmds[i + 1] * h);
    let (mut i, mut open) = (0, false);
    while i < cmds.len() {
        match cmds[i] as u8 {
            0 => {
                if open {
                    b.end(true);
                }
                b.begin(q(i + 1));
                open = true;
                i += 3;
            }
            1 => {
                b.line_to(q(i + 1));
                i += 3;
            }
            2 => {
                b.quadratic_bezier_to(q(i + 1), q(i + 3));
                i += 5;
            }
            3 => {
                b.cubic_bezier_to(q(i + 1), q(i + 3), q(i + 5));
                i += 7;
            }
            _ => {
                if open {
                    b.close();
                }
                open = false;
                i += 1;
            }
        }
    }
    if open {
        b.end(true);
    }
    b.build()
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

fn half(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // The top half of an ellipse filling the box, flat edge down; `inner` hollows it out.
    let (rx, ry, k) = (w / 2.0, h, v("inner"));
    let steps = 96;
    let at = |r: f32, i: usize| {
        ellipse_pt(
            0.0,
            h / 2.0,
            rx * r,
            ry * r,
            PI + PI * i as f32 / steps as f32,
        )
    };
    let mut b = Path::builder();
    b.begin(at(1.0, 0));
    for i in 1..=steps {
        b.line_to(at(1.0, i));
    }
    if k > 0.001 {
        for i in (0..=steps).rev() {
            b.line_to(at(k, i));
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

fn close_poly(pts: &[Point]) -> Path {
    rounded_polygon(pts, 0.0)
}

fn sparkle(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // Tips joined by curves pulled towards the centre: a twinkle.
    let n = v("points").round() as usize;
    let pinch = v("pinch");
    let (rx, ry) = (w / 2.0, h / 2.0);
    let mut b = Path::builder();
    for i in 0..=n {
        let a = -FRAC_PI_2 + TAU * i as f32 / n as f32;
        let tip = ellipse_pt(0.0, 0.0, rx, ry, a);
        if i == 0 {
            b.begin(tip);
            continue;
        }
        let mid = a - PI / n as f32;
        let k = 1.0 - pinch;
        b.quadratic_bezier_to(ellipse_pt(0.0, 0.0, rx * k * 0.5, ry * k * 0.5, mid), tip);
    }
    b.close();
    b.build()
}

fn drop(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // A round bottom pulled up to a tip; `point` sharpens it.
    let (hw, hh) = (w / 2.0, h / 2.0);
    let r = hw.min(h * 0.5);
    let cy = hh - r;
    let k = 1.0 - v("point");
    let mut b = Path::builder();
    b.begin(point(0.0, -hh));
    b.cubic_bezier_to(
        point(hw * (0.1 + 0.6 * k), -hh + h * 0.22),
        point(hw, cy - r * 0.7),
        point(hw, cy),
    );
    b.cubic_bezier_to(
        point(hw, cy + r * 0.55),
        point(hw * 0.55, hh),
        point(0.0, hh),
    );
    b.cubic_bezier_to(
        point(-hw * 0.55, hh),
        point(-hw, cy + r * 0.55),
        point(-hw, cy),
    );
    b.cubic_bezier_to(
        point(-hw, cy - r * 0.7),
        point(-hw * (0.1 + 0.6 * k), -hh + h * 0.22),
        point(0.0, -hh),
    );
    b.close();
    b.build()
}

fn trapezoid(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let (hw, hh) = (w / 2.0, h / 2.0);
    let t = hw * v("top");
    rounded_polygon(
        &[point(-t, -hh), point(t, -hh), point(hw, hh), point(-hw, hh)],
        v("roundness"),
    )
}

fn parallelogram(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let (hw, hh) = (w / 2.0, h / 2.0);
    let s = w * v("slant") / 2.0;
    rounded_polygon(
        &[
            point(-hw + 2.0 * s, -hh),
            point(hw, -hh),
            point(hw - 2.0 * s, hh),
            point(-hw, hh),
        ],
        v("roundness"),
    )
}

fn frame(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let (hw, hh) = (w / 2.0, h / 2.0);
    let t = v("thickness") * w.min(h) / 2.0;
    let mut b = Path::builder();
    for (x, y, wind) in [(hw, hh, true), (hw - t, hh - t, false)] {
        if x <= 0.0 || y <= 0.0 {
            continue;
        }
        let pts = [point(-x, -y), point(x, -y), point(x, y), point(-x, y)];
        let order: Vec<_> = if wind {
            pts.to_vec()
        } else {
            pts.iter().rev().copied().collect()
        };
        b.begin(order[0]);
        for q in &order[1..] {
            b.line_to(*q);
        }
        b.close();
    }
    b.build()
}

/// A closed outline whose radius at angle `a` (from the top, clockwise) is `r(a)` of the box.
fn polar(w: f32, h: f32, steps: usize, r: impl Fn(f32) -> f32) -> Path {
    let pts: Vec<_> = (0..steps)
        .map(|i| {
            let a = TAU * i as f32 / steps as f32;
            let k = r(a);
            ellipse_pt(0.0, 0.0, w / 2.0 * k, h / 2.0 * k, a - FRAC_PI_2)
        })
        .collect();
    close_poly(&pts)
}

fn scallop(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // A circle with round bumps: a seal or price badge.
    let n = v("bumps").round();
    let d = v("depth");
    polar(w, h, 360, |a| {
        1.0 - d + d * ((a * n / 2.0).sin().abs()).powf(0.6)
    })
}

fn flower(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let n = v("petals").round();
    let inner = v("inner");
    polar(w, h, 360, |a| {
        inner + (1.0 - inner) * ((a * n / 2.0).cos().abs())
    })
}

fn squircle(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // A superellipse: 2 is an ellipse, higher squares it off.
    let e = 2.0 / v("curve");
    let pts: Vec<_> = (0..256)
        .map(|i| {
            let a = TAU * i as f32 / 256.0;
            let (c, s) = (a.cos(), a.sin());
            point(
                w / 2.0 * c.signum() * c.abs().powf(e),
                h / 2.0 * s.signum() * s.abs().powf(e),
            )
        })
        .collect();
    close_poly(&pts)
}

fn chevron(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let (hw, hh) = (w / 2.0, h / 2.0);
    let t = w * v("thickness");
    rounded_polygon(
        &[
            point(-hw, -hh),
            point(-hw + t, -hh),
            point(hw, 0.0),
            point(-hw + t, hh),
            point(-hw, hh),
            point(hw - t, 0.0),
        ],
        v("roundness"),
    )
}

fn double_arrow(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let (hw, hh) = (w / 2.0, h / 2.0);
    let head = (w * v("head")).min(hw);
    let shaft = h * v("shaft") / 2.0;
    rounded_polygon(
        &[
            point(-hw, 0.0),
            point(-hw + head, -hh),
            point(-hw + head, -shaft),
            point(hw - head, -shaft),
            point(hw - head, -hh),
            point(hw, 0.0),
            point(hw - head, hh),
            point(hw - head, shaft),
            point(-hw + head, shaft),
            point(-hw + head, hh),
        ],
        v("roundness"),
    )
}

fn zigzag(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let n = (v("zigs").round() as usize).max(1) * 2;
    let mut b = Path::builder();
    for i in 0..=n {
        let x = -w / 2.0 + w * i as f32 / n as f32;
        let y = if i % 2 == 0 { h / 2.0 } else { -h / 2.0 };
        if i == 0 {
            b.begin(point(x, y));
        } else {
            b.line_to(point(x, y));
        }
    }
    b.end(false);
    b.build()
}

fn spiral(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let turns = v("turns");
    let steps = (turns * 64.0).ceil().max(16.0) as usize;
    let mut b = Path::builder();
    for i in 0..=steps {
        let t = i as f32 / steps as f32;
        let a = TAU * turns * t;
        let q = ellipse_pt(0.0, 0.0, w / 2.0 * t, h / 2.0 * t, a - FRAC_PI_2);
        if i == 0 {
            b.begin(q);
        } else {
            b.line_to(q);
        }
    }
    b.end(false);
    b.build()
}

fn round_bubble(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // An oval with a tail at the bottom; `tail` moves it left to right.
    let (rx, ry) = (w / 2.0, h * 0.42);
    let cy = -h / 2.0 + ry;
    let t = (v("tail") - 0.5) * 1.2;
    let a0 = FRAC_PI_2 + t - 0.22;
    let a1 = FRAC_PI_2 + t + 0.22;
    let mut b = Path::builder();
    let steps = 96;
    let span = TAU - (a1 - a0);
    for i in 0..=steps {
        let a = a1 + span * i as f32 / steps as f32;
        let q = ellipse_pt(0.0, cy, rx, ry, a);
        if i == 0 {
            b.begin(q);
        } else {
            b.line_to(q);
        }
    }
    b.line_to(point(rx * (t * 0.9 - 0.15), h / 2.0));
    b.close();
    b.build()
}

fn thought(w: f32, h: f32, _v: &dyn Fn(&str) -> f32) -> Path {
    // A cloud of bumps with two small circles trailing off.
    let mut b = Path::builder();
    let (rx, ry, cy) = (w / 2.0, h * 0.36, -h / 2.0 + h * 0.36);
    let pts: Vec<_> = (0..240)
        .map(|i| {
            let a = TAU * i as f32 / 240.0;
            let k = 0.86 + 0.14 * ((a * 4.0).sin().abs()).powf(0.5);
            ellipse_pt(0.0, cy, rx * k, ry * k, a)
        })
        .collect();
    b.begin(pts[0]);
    for q in &pts[1..] {
        b.line_to(*q);
    }
    b.close();
    for (x, y, r) in [(-0.3, 0.3, 0.09), (-0.42, 0.44, 0.055)] {
        b.add_ellipse(
            point(w * x, h * y),
            lyon::math::vector(w * r, h * r),
            lyon::math::Angle::radians(0.0),
            Winding::Positive,
        );
    }
    b.build()
}

fn shout(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // A jagged burst bubble: an exclamation callout.
    let n = v("spikes").round() as usize;
    let pts: Vec<_> = (0..n * 2)
        .map(|i| {
            let k = if i % 2 == 0 { 1.0 } else { 0.78 };
            let j = 1.0 + 0.06 * ((i * 7 % 5) as f32 - 2.0) / 2.0;
            ellipse_pt(
                0.0,
                0.0,
                w / 2.0 * k * j.min(1.0),
                h / 2.0 * k * j.min(1.0),
                -FRAC_PI_2 + PI * i as f32 / n as f32,
            )
        })
        .collect();
    close_poly(&pts)
}

fn ribbon(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // A band with lower, notched tails showing at both ends behind it.
    let (hw, hh) = (w / 2.0, h / 2.0);
    let tail = w * v("ends");
    let drop = h * 0.3;
    let fx = hw - tail * 0.7;
    let mid = (-hh + drop + hh) / 2.0;
    let mut b = Path::builder();
    for pts in [
        [
            point(-fx, -hh),
            point(fx, -hh),
            point(fx, hh - drop),
            point(-fx, hh - drop),
            point(-fx, -hh),
        ],
        [
            point(-hw, -hh + drop),
            point(-fx + tail * 0.3, -hh + drop),
            point(-fx + tail * 0.3, hh),
            point(-hw, hh),
            point(-hw + tail * 0.35, mid),
        ],
        [
            point(hw, -hh + drop),
            point(hw - tail * 0.35, mid),
            point(hw, hh),
            point(fx - tail * 0.3, hh),
            point(fx - tail * 0.3, -hh + drop),
        ],
    ] {
        b.begin(pts[0]);
        for q in &pts[1..] {
            b.line_to(*q);
        }
        b.close();
    }
    b.build()
}

fn banner(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // A band with V-notched ends.
    let (hw, hh) = (w / 2.0, h / 2.0);
    let n = w * v("notch");
    close_poly(&[
        point(-hw, -hh),
        point(hw, -hh),
        point(hw - n, 0.0),
        point(hw, hh),
        point(-hw, hh),
        point(-hw + n, 0.0),
    ])
}

fn tag(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // A price tag pointing left, with a hole.
    let (hw, hh) = (w / 2.0, h / 2.0);
    let p = w * v("point");
    let mut b = Path::builder();
    let pts = [
        point(-hw, 0.0),
        point(-hw + p, -hh),
        point(hw, -hh),
        point(hw, hh),
        point(-hw + p, hh),
    ];
    b.begin(pts[0]);
    for q in &pts[1..] {
        b.line_to(*q);
    }
    b.close();
    b.add_ellipse(
        point(-hw + p * 0.9, 0.0),
        lyon::math::vector(h * 0.1, h * 0.1),
        lyon::math::Angle::radians(0.0),
        Winding::Negative,
    );
    b.build()
}

fn stamp(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // A postage stamp: a rectangle with round bites along every edge.
    let (hw, hh) = (w / 2.0, h / 2.0);
    let n = v("holes").round().max(2.0);
    let step = w.min(h) / n;
    let r = step * 0.3;
    let mut b = Path::builder();
    b.begin(point(-hw, -hh));
    let corners = [
        point(-hw, -hh),
        point(hw, -hh),
        point(hw, hh),
        point(-hw, hh),
    ];
    for i in 0..4 {
        let (a, c) = (corners[i], corners[(i + 1) % 4]);
        let len = (c - a).length();
        let dir = (c - a) / len;
        let inward = lyon::math::vector(-dir.y, dir.x);
        let count = (len / step).round().max(1.0) as usize;
        let gap = len / count as f32;
        for k in 0..count {
            let mid = a + dir * (gap * (k as f32 + 0.5));
            if k == 0 && i == 0 {
                b.line_to(a);
            }
            b.line_to(mid - dir * r);
            b.quadratic_bezier_to(mid + inward * r * 1.6, mid + dir * r);
        }
        b.line_to(c);
    }
    b.close();
    b.build()
}

fn l_shape(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    let (hw, hh) = (w / 2.0, h / 2.0);
    let (tx, ty) = (w * v("thickness"), h * v("thickness"));
    rounded_polygon(
        &[
            point(-hw, -hh),
            point(-hw + tx, -hh),
            point(-hw + tx, hh - ty),
            point(hw, hh - ty),
            point(hw, hh),
            point(-hw, hh),
        ],
        v("roundness"),
    )
}

fn cross_rotated(w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Path {
    // The cross turned 45° in a unit square, then stretched to the box: an X.
    let s = std::f32::consts::FRAC_1_SQRT_2;
    let t =
        lyon::math::Transform::rotation(lyon::math::Angle::degrees(45.0)).then_scale(s * w, s * h);
    cross(1.0, 1.0, v).transformed(&t)
}

pub static LIBRARY: &[ShapeDef] = &[
    shape(
        "polygon",
        "Polygon",
        "basic",
        "pentagon hexagon sides",
        POLYGON,
        polygon,
    ),
    shape(
        "pentagon",
        "Pentagon",
        "basic",
        "polygon five",
        PENTAGON,
        polygon,
    ),
    shape(
        "hexagon",
        "Hexagon",
        "basic",
        "polygon six honeycomb",
        HEXAGON,
        polygon,
    ),
    shape(
        "octagon",
        "Octagon",
        "basic",
        "polygon eight stop",
        OCTAGON,
        polygon,
    ),
    shape(
        "triangle",
        "Triangle",
        "basic",
        "",
        &[p("apex", 0.5, 0.0, 1.0), p("roundness", 0.0, 0.0, 1.0)],
        triangle,
    ),
    shape(
        "rightTriangle",
        "Right triangle",
        "basic",
        "corner",
        &[p("apex", 0.0, 0.0, 1.0), p("roundness", 0.0, 0.0, 1.0)],
        triangle,
    ),
    shape(
        "diamond",
        "Diamond",
        "basic",
        "rhombus",
        &[p("roundness", 0.0, 0.0, 1.0)],
        diamond,
    ),
    shape(
        "trapezoid",
        "Trapezoid",
        "basic",
        "",
        &[p("top", 0.55, 0.0, 1.0), p("roundness", 0.0, 0.0, 1.0)],
        trapezoid,
    )
    .aspect(1.4),
    shape(
        "parallelogram",
        "Parallelogram",
        "basic",
        "slant",
        &[p("slant", 0.3, 0.0, 0.95), p("roundness", 0.0, 0.0, 1.0)],
        parallelogram,
    )
    .aspect(1.5),
    shape(
        "squircle",
        "Squircle",
        "basic",
        "rounded square app icon",
        &[p("curve", 4.0, 2.0, 12.0)],
        squircle,
    ),
    shape("star", "Star", "basic", "", STAR, star),
    shape(
        "star6",
        "Star 6",
        "basic",
        "star of david six",
        &[
            p("points", 6.0, 3.0, 64.0),
            p("inner", 0.55, 0.05, 1.0),
            p("roundness", 0.0, 0.0, 1.0),
        ],
        star,
    ),
    shape(
        "sparkle",
        "Sparkle",
        "basic",
        "twinkle shine star magic",
        &[p("points", 4.0, 3.0, 16.0), p("pinch", 0.6, 0.0, 1.0)],
        sparkle,
    ),
    shape(
        "burst",
        "Burst",
        "basic",
        "explosion seal badge",
        &[p("spikes", 16.0, 6.0, 64.0), p("inner", 0.8, 0.3, 0.98)],
        burst,
    ),
    shape("cross", "Cross", "basic", "plus add", CROSS, cross),
    shape(
        "xShape",
        "X",
        "basic",
        "cross close times",
        CROSS,
        cross_rotated,
    ),
    shape(
        "ring",
        "Ring",
        "basic",
        "donut circle",
        &[p("inner", 0.6, 0.0, 0.98)],
        ring,
    )
    .even_odd(),
    shape("arc", "Arc", "basic", "progress", ARC, arc),
    shape(
        "pie",
        "Pie",
        "basic",
        "chart slice pacman",
        &[
            p("start", 0.0, -360.0, 360.0),
            p("sweep", 270.0, -360.0, 360.0),
            p("inner", 0.0, 0.0, 0.98),
        ],
        arc,
    ),
    shape(
        "semicircle",
        "Semicircle",
        "basic",
        "half circle dome",
        &[p("inner", 0.0, 0.0, 0.98)],
        half,
    )
    .aspect(2.0),
    shape(
        "halfRing",
        "Half ring",
        "basic",
        "arch rainbow",
        &[p("inner", 0.6, 0.0, 0.98)],
        half,
    )
    .aspect(2.0),
    shape("heart", "Heart", "basic", "love", &[], heart),
    shape(
        "crescent",
        "Crescent",
        "basic",
        "moon",
        &[p("offset", 0.3, 0.05, 0.9)],
        crescent,
    ),
    shape(
        "drop",
        "Drop",
        "basic",
        "teardrop water",
        &[p("point", 0.4, 0.0, 1.0)],
        drop,
    )
    .aspect(0.75),
    shape("capsule", "Capsule", "basic", "pill", &[], capsule).aspect(2.4),
    shape(
        "gear",
        "Gear",
        "basic",
        "cog settings",
        &[
            p("teeth", 10.0, 4.0, 48.0),
            p("depth", 0.18, 0.02, 0.6),
            p("hole", 0.3, 0.0, 0.9),
        ],
        gear,
    )
    .even_odd(),
    shape(
        "flower",
        "Flower",
        "basic",
        "petals multifoil",
        &[p("petals", 6.0, 3.0, 24.0), p("inner", 0.45, 0.0, 0.95)],
        flower,
    ),
    shape(
        "frame",
        "Frame",
        "basic",
        "border square outline",
        &[p("thickness", 0.18, 0.02, 0.98)],
        frame,
    )
    .even_odd(),
    shape(
        "lShape",
        "L shape",
        "basic",
        "corner",
        &[
            p("thickness", 0.35, 0.05, 0.95),
            p("roundness", 0.0, 0.0, 1.0),
        ],
        l_shape,
    ),
    shape(
        "arrow",
        "Arrow",
        "arrows",
        "right",
        &[
            p("head", 0.4, 0.05, 0.95),
            p("shaft", 0.4, 0.05, 1.0),
            p("roundness", 0.0, 0.0, 1.0),
        ],
        arrow,
    )
    .aspect(1.6),
    shape(
        "doubleArrow",
        "Double arrow",
        "arrows",
        "both ways left right",
        &[
            p("head", 0.3, 0.05, 0.5),
            p("shaft", 0.4, 0.05, 1.0),
            p("roundness", 0.0, 0.0, 1.0),
        ],
        double_arrow,
    )
    .aspect(2.0),
    shape(
        "chevron",
        "Chevron",
        "arrows",
        "next angle",
        &[
            p("thickness", 0.4, 0.05, 0.9),
            p("roundness", 0.0, 0.0, 1.0),
        ],
        chevron,
    )
    .aspect(0.8),
    shape("line", "Line", "arrows", "stroke rule", &[], line)
        .open()
        .aspect(4.0),
    shape(
        "wave",
        "Wave",
        "arrows",
        "sine squiggle",
        &[p("cycles", 2.0, 0.25, 20.0)],
        wave,
    )
    .aspect(3.0)
    .open(),
    shape(
        "zigzag",
        "Zigzag",
        "arrows",
        "jagged line",
        &[p("zigs", 4.0, 1.0, 40.0)],
        zigzag,
    )
    .aspect(3.0)
    .open(),
    shape(
        "spiral",
        "Spiral",
        "arrows",
        "swirl twirl",
        &[p("turns", 3.0, 0.5, 12.0)],
        spiral,
    )
    .open(),
    shape(
        "bubble",
        "Speech bubble",
        "callouts",
        "chat talk",
        &[p("tail", 0.3, 0.0, 1.0), p("roundness", 0.5, 0.0, 1.0)],
        bubble,
    )
    .aspect(1.25),
    shape(
        "roundBubble",
        "Round bubble",
        "callouts",
        "chat talk oval",
        &[p("tail", 0.3, 0.0, 1.0)],
        round_bubble,
    )
    .aspect(1.3),
    shape(
        "thought",
        "Thought bubble",
        "callouts",
        "think cloud",
        &[],
        thought,
    )
    .aspect(1.3),
    shape(
        "shout",
        "Shout",
        "callouts",
        "exclaim boom burst",
        &[p("spikes", 14.0, 6.0, 40.0)],
        shout,
    )
    .aspect(1.2),
    shape(
        "scallop",
        "Seal",
        "decor",
        "badge sticker scallop",
        &[p("bumps", 16.0, 6.0, 48.0), p("depth", 0.12, 0.02, 0.4)],
        scallop,
    ),
    shape(
        "ribbon",
        "Ribbon",
        "decor",
        "banner title",
        &[p("ends", 0.2, 0.05, 0.4)],
        ribbon,
    )
    .aspect(3.2),
    shape(
        "banner",
        "Banner",
        "decor",
        "flag label",
        &[p("notch", 0.08, 0.0, 0.3)],
        banner,
    )
    .aspect(3.0),
    shape(
        "tag",
        "Tag",
        "decor",
        "price label sale",
        &[p("point", 0.25, 0.05, 0.6)],
        tag,
    )
    .aspect(1.8)
    .even_odd(),
    shape(
        "stamp",
        "Stamp",
        "decor",
        "postage perforated",
        &[p("holes", 8.0, 3.0, 30.0)],
        stamp,
    )
    .aspect(0.8),
];

const POLYGON: &[ShapeParam] = &[
    p("sides", 6.0, 3.0, 64.0),
    p("roundness", 0.0, 0.0, 1.0),
    p("rotation", 0.0, -360.0, 360.0),
];
const PENTAGON: &[ShapeParam] = &[
    p("sides", 5.0, 3.0, 64.0),
    p("roundness", 0.0, 0.0, 1.0),
    p("rotation", 0.0, -360.0, 360.0),
];
const HEXAGON: &[ShapeParam] = &[
    p("sides", 6.0, 3.0, 64.0),
    p("roundness", 0.0, 0.0, 1.0),
    p("rotation", 30.0, -360.0, 360.0),
];
const OCTAGON: &[ShapeParam] = &[
    p("sides", 8.0, 3.0, 64.0),
    p("roundness", 0.0, 0.0, 1.0),
    p("rotation", 22.5, -360.0, 360.0),
];
const STAR: &[ShapeParam] = &[
    p("points", 5.0, 3.0, 64.0),
    p("inner", 0.45, 0.05, 1.0),
    p("roundness", 0.0, 0.0, 1.0),
];
const CROSS: &[ShapeParam] = &[
    p("thickness", 0.33, 0.05, 0.95),
    p("roundness", 0.0, 0.0, 1.0),
];
const ARC: &[ShapeParam] = &[
    p("start", 0.0, -360.0, 360.0),
    p("sweep", 270.0, -360.0, 360.0),
    p("inner", 0.6, 0.0, 0.98),
];

/// `path` as flat commands, the same encoding as the picture shapes: 0 move x y, 1 line x y,
/// 2 quad cx cy x y, 3 cubic c1x c1y c2x c2y x y, 4 close.
pub fn commands(path: &Path) -> Vec<f32> {
    use lyon::path::Event;
    let mut out = Vec::new();
    for e in path.iter() {
        match e {
            Event::Begin { at } => out.extend([0.0, at.x, at.y]),
            Event::Line { to, .. } => out.extend([1.0, to.x, to.y]),
            Event::Quadratic { ctrl, to, .. } => out.extend([2.0, ctrl.x, ctrl.y, to.x, to.y]),
            Event::Cubic {
                ctrl1, ctrl2, to, ..
            } => out.extend([3.0, ctrl1.x, ctrl1.y, ctrl2.x, ctrl2.y, to.x, to.y]),
            Event::End { close: true, .. } => out.push(4.0),
            Event::End { .. } => {}
        }
    }
    out
}

/// Every shape: the adjustable ones, then the picture shapes.
pub fn all() -> impl Iterator<Item = &'static ShapeDef> {
    LIBRARY.iter().chain(ICONS)
}

pub fn get(id: &str) -> Option<&'static ShapeDef> {
    all().find(|s| s.id == id)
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
            let mesh = if def.open {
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
    fn picture_shapes_fill_their_box() {
        let mut ids = std::collections::BTreeSet::new();
        for def in all() {
            assert!(ids.insert(def.id), "{} twice", def.id);
            assert!(
                GROUPS.contains(&def.group),
                "{}: group {}",
                def.id,
                def.group
            );
        }
        for def in ICONS {
            let path = def.path(100.0, 100.0, &BTreeMap::new());
            let r = lyon::algorithms::aabb::bounding_box(path.iter());
            assert!(
                r.min.x >= -50.5 && r.max.x <= 50.5 && r.min.y >= -50.5 && r.max.y <= 50.5,
                "{} out of bounds: {r:?}",
                def.id
            );
            // Drawn big enough to read: most of the box on its longer side.
            assert!(
                r.width().max(r.height()) > 60.0,
                "{} is tiny: {r:?}",
                def.id
            );
            assert!(
                fill(&path, false, 0.2).area() > 300.0,
                "{} has no area",
                def.id
            );
        }
    }

    #[test]
    fn commands_round_trip_a_picture_shape() {
        let def = get("check").unwrap();
        let cmds = commands(&def.path(1.0, 1.0, &BTreeMap::new()));
        assert_eq!(cmds[0], 0.0);
        assert_eq!(cmds.last(), Some(&4.0));
        let back = icon_path(&cmds, 1.0, 1.0);
        assert_eq!(commands(&back), cmds);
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
