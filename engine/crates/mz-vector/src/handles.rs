//! On-canvas handles for the adjustable shapes: dots that reshape a shape when dragged. Each
//! handle drives one parameter, either along a straight track (a star's inner radius, an
//! arrow's head) or round the centre (an arc's sweep). Positions are element-local, in the
//! same `w × h` box the shape is built in.

use std::f32::consts::{FRAC_PI_2, PI, TAU};

use lyon::math::{point, Point};

/// A dot on a shape.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Handle {
    pub param: &'static str,
    /// Where the dot is now, element-local.
    pub pos: Point,
    track: Track,
}

#[derive(Clone, Copy, Debug, PartialEq)]
enum Track {
    /// The value runs from `v0` at `from` to `v1` at `to`.
    Line {
        from: Point,
        to: Point,
        v0: f32,
        v1: f32,
    },
    /// Degrees round an ellipse centred on `centre`: `base` (radians, from 3 o'clock, clockwise)
    /// is value 0.
    Turn { centre: Point, base: f32 },
}

impl Handle {
    fn line(param: &'static str, from: Point, to: Point, v0: f32, v1: f32, v: f32) -> Self {
        let t = if v1 == v0 { 0.0 } else { (v - v0) / (v1 - v0) };
        Handle {
            param,
            pos: from.lerp(to, t),
            track: Track::Line { from, to, v0, v1 },
        }
    }

    /// The value for a dot dragged to `at` (element-local). Not clamped to the parameter's
    /// range; the shape clamps it.
    pub fn value_at(&self, at: Point) -> f32 {
        match self.track {
            Track::Line { from, to, v0, v1 } => {
                let d = to - from;
                let len2 = d.square_length();
                let t = if len2 == 0.0 {
                    0.0
                } else {
                    ((at - from).dot(d) / len2).clamp(0.0, 1.0)
                };
                v0 + (v1 - v0) * t
            }
            Track::Turn { centre, base } => {
                let a = (at.y - centre.y).atan2(at.x - centre.x);
                (a - base).rem_euclid(TAU).to_degrees()
            }
        }
    }
}

fn on_ellipse(rx: f32, ry: f32, a: f32) -> Point {
    point(rx * a.cos(), ry * a.sin())
}

/// The handles of shape `id` in a `w × h` box with values from `v`. Empty for shapes without
/// any (picture shapes, the heart).
pub fn handles(id: &str, w: f32, h: f32, v: &dyn Fn(&str) -> f32) -> Vec<Handle> {
    let (hw, hh) = (w / 2.0, h / 2.0);
    let c = point(0.0, 0.0);
    // A track from the centre out along angle `a` (radians from 3 o'clock) to the box edge.
    let ray =
        |param, a: f32, value: f32| Handle::line(param, c, on_ellipse(hw, hh, a), 0.0, 1.0, value);
    let across_top =
        |param, value: f32| Handle::line(param, point(-hw, -hh), point(hw, -hh), 0.0, 1.0, value);
    match id {
        "polygon" | "pentagon" | "hexagon" | "octagon" => {
            // Roundness: from the first corner towards the middle of its edge.
            let n = v("sides").round().max(3.0);
            let r = v("rotation").to_radians();
            let a0 = -FRAC_PI_2 + r;
            let p0 = on_ellipse(hw, hh, a0);
            let p1 = on_ellipse(hw, hh, a0 + TAU / n);
            vec![Handle::line(
                "roundness",
                p0,
                p0.lerp(p1, 0.5),
                0.0,
                1.0,
                v("roundness"),
            )]
        }
        "star" | "star6" | "burst" => {
            let n = v(if id == "burst" { "spikes" } else { "points" })
                .round()
                .max(3.0);
            vec![ray("inner", -FRAC_PI_2 + PI / n, v("inner"))]
        }
        "sparkle" => {
            // The curve's pull: at the centre the sides pinch right in.
            let n = v("points").round().max(3.0);
            let a = -FRAC_PI_2 + PI / n;
            vec![Handle::line(
                "pinch",
                on_ellipse(hw * 0.5, hh * 0.5, a),
                c,
                0.0,
                1.0,
                v("pinch"),
            )]
        }
        "flower" => {
            let n = v("petals").round().max(3.0);
            vec![ray("inner", -FRAC_PI_2 + PI / n, v("inner"))]
        }
        "triangle" | "rightTriangle" => vec![across_top("apex", v("apex"))],
        "trapezoid" => vec![Handle::line(
            "top",
            point(0.0, -hh),
            point(hw, -hh),
            0.0,
            1.0,
            v("top"),
        )],
        "parallelogram" => vec![across_top("slant", v("slant"))],
        "diamond" => vec![Handle::line(
            "roundness",
            point(0.0, -hh),
            point(hw / 2.0, -hh / 2.0),
            0.0,
            1.0,
            v("roundness"),
        )],
        "cross" => vec![Handle::line(
            "thickness",
            point(0.0, -hh),
            point(hw, -hh),
            0.0,
            1.0,
            v("thickness"),
        )],
        "ring" => vec![ray("inner", -FRAC_PI_2, v("inner"))],
        "arc" | "pie" => {
            // Sweep round the outside, from where the arc starts; the hole on the start edge.
            let start = v("start").to_radians() - FRAC_PI_2;
            let end = start + v("sweep").to_radians();
            vec![
                Handle {
                    param: "sweep",
                    pos: on_ellipse(hw, hh, end),
                    track: Track::Turn {
                        centre: c,
                        base: start,
                    },
                },
                ray("inner", start, v("inner")),
            ]
        }
        "semicircle" | "halfRing" => vec![Handle::line(
            "inner",
            point(0.0, hh),
            point(0.0, -hh),
            0.0,
            1.0,
            v("inner"),
        )],
        "crescent" => vec![Handle::line(
            "offset",
            point(-hw, 0.0),
            point(hw, 0.0),
            0.0,
            1.0,
            v("offset"),
        )],
        "gear" => vec![ray("hole", -FRAC_PI_2, v("hole"))],
        "scallop" => vec![Handle::line(
            "depth",
            point(0.0, -hh),
            c,
            0.0,
            1.0,
            v("depth"),
        )],
        "frame" => {
            let m = w.min(h) / 2.0;
            vec![Handle::line(
                "thickness",
                point(hw, -hh),
                point(hw - m, -hh + m),
                0.0,
                1.0,
                v("thickness"),
            )]
        }
        "lShape" | "chevron" => vec![across_top("thickness", v("thickness"))],
        "arrow" => vec![
            Handle::line("head", point(hw, -hh), point(-hw, -hh), 0.0, 1.0, v("head")),
            Handle::line(
                "shaft",
                point(-hw, 0.0),
                point(-hw, -hh),
                0.0,
                1.0,
                v("shaft"),
            ),
        ],
        "doubleArrow" => vec![
            across_top("head", v("head")),
            Handle::line("shaft", c, point(0.0, -hh), 0.0, 1.0, v("shaft")),
        ],
        "bubble" => vec![Handle::line(
            "tail",
            point(-hw * 0.85, hh),
            point(hw * 0.85, hh),
            0.0,
            1.0,
            v("tail"),
        )],
        "roundBubble" => vec![Handle::line(
            "tail",
            point(-0.69 * hw, hh),
            point(0.39 * hw, hh),
            0.0,
            1.0,
            v("tail"),
        )],
        "banner" => vec![Handle::line(
            "notch",
            point(hw, 0.0),
            point(-hw, 0.0),
            0.0,
            1.0,
            v("notch"),
        )],
        "tag" => vec![across_top("point", v("point"))],
        _ => Vec::new(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::shapes::{all, get};
    use std::collections::BTreeMap;

    fn defaults(id: &str) -> impl Fn(&str) -> f32 + '_ {
        let def = get(id).unwrap();
        move |name: &str| {
            def.params
                .iter()
                .find(|p| p.name == name)
                .map_or(0.0, |p| p.default)
        }
    }

    #[test]
    fn every_handle_drives_a_real_parameter_and_round_trips() {
        for def in all() {
            for h in handles(def.id, 200.0, 100.0, &defaults(def.id)) {
                let p = def
                    .params
                    .iter()
                    .find(|p| p.name == h.param)
                    .unwrap_or_else(|| panic!("{}: no parameter {}", def.id, h.param));
                // Dropping the dot where it is keeps the value.
                let back = h.value_at(h.pos);
                assert!(
                    (back - p.default).abs() < 0.01 * (p.max - p.min).max(1.0),
                    "{}.{}: {} → {}",
                    def.id,
                    h.param,
                    p.default,
                    back
                );
            }
        }
    }

    #[test]
    fn dragging_a_star_dot_outwards_fattens_it() {
        let star = get("star").unwrap();
        let h = handles("star", 100.0, 100.0, &defaults("star"))[0];
        let v = h.value_at(point(h.pos.x * 1.5, h.pos.y * 1.5));
        assert!(v > 0.6, "{v}");
        let values = BTreeMap::from([("inner".to_string(), v)]);
        let thin = crate::tess::fill(&star.path(100.0, 100.0, &BTreeMap::new()), false, 0.1).area();
        let fat = crate::tess::fill(&star.path(100.0, 100.0, &values), false, 0.1).area();
        assert!(fat > thin);
    }

    #[test]
    fn the_arc_dot_turns_round_the_centre() {
        let h = handles("arc", 100.0, 100.0, &defaults("arc"))[0];
        assert_eq!(h.param, "sweep");
        // Straight down from the centre is half a turn on from the top.
        assert!((h.value_at(point(0.0, 40.0)) - 180.0).abs() < 0.5);
    }
}
