//! Gold Motion's built-in ("native") effects: the ones its XML declares without a shader, which
//! the app implements in code (ADR-0024; evidence in `analysis/gold-motion-7.0.2/native-effects.md`).
//!
//! Each is dispatched by its Gold id. Effects that change the element itself (text spacing,
//! stroke overrides, parts) apply while it is drawn; effects that move it (move along path,
//! parenting helper) apply in [`crate::layout`]; copies and time effects run in the effect chain.

use std::collections::BTreeMap;

use mz_effects::Value;
use mz_model::effect::EffectInstance;
use mz_model::{Affine2, Element, EvalCtx};

pub(crate) mod drawing;
pub(crate) mod parts;
pub(crate) mod placement;
pub(crate) mod stagger;
pub(crate) mod text;

use stagger::{shuffle_seed, Shape, Stagger, REPEAT_SEED};

pub(crate) const REPEAT: &str = "com.alightcreative.effects.repeat";
pub(crate) const REPEAT_GRID: &str = "com.alightcreative.effects.repeat.grid";
pub(crate) const REPEAT_LINE: &str = "com.alightcreative.effects.repeat.line";
pub(crate) const REPEAT_RADIAL: &str = "com.alightcreative.effects.repeat.radial";
pub(crate) const REPEAT_SCATTER: &str = "com.alightcreative.effects.repeat.scatter";
pub(crate) const REPEAT_PATH: &str = "com.alightcreative.effects.repeat.path";
pub(crate) const ECHO_KEYFRAMES: &str = "com.alightcreative.effects.repeat.echokf";
pub(crate) const TIME_QUANT: &str = "com.alightcreative.effects.timequant";

/// Effects that draw copies of the layer (run in the effect chain).
pub(crate) fn is_copies(id: &str) -> bool {
    matches!(
        id,
        REPEAT
            | REPEAT_GRID
            | REPEAT_LINE
            | REPEAT_RADIAL
            | REPEAT_SCATTER
            | REPEAT_PATH
            | ECHO_KEYFRAMES
    )
}

/// Effects applied while the element is drawn, which leave the effect chain alone.
pub(crate) fn is_element_fx(id: &str) -> bool {
    matches!(
        id,
        TIME_QUANT
            | text::TEXT_SPACING
            | text::TEXT_TRANSFORM
            | text::TEXT_ANIMATOR
            | drawing::DRAWING_PROGRESS
            | drawing::STROKE_COLOR
            | drawing::STROKE_TAPER
            | placement::PARENT_HELPER
            | parts::GROW_PARTS
            | parts::SHAKE_PARTS
            | parts::MORPH_PATH
    ) || placement::MOVE_ALONG_PATH.contains(&id)
}

/// The element as Gold's element effects leave it (text spacing, stroke trim and colour, path
/// morph; `scene` holds the layer beneath), or `None` when none apply.
pub(crate) fn prepare(el: &Element, ctx: EvalCtx, scene: &mz_model::Scene) -> Option<Element> {
    if !el
        .effects
        .iter()
        .any(|e| e.enabled && is_element_fx(&e.effect))
    {
        return None;
    }
    let mut out = el.clone();
    let spaced = text::spacing(&mut out, ctx);
    let stroked = drawing::strokes(&mut out, ctx);
    let morphed = parts::morph(&mut out, ctx, scene);
    (spaced || stroked || morphed).then_some(out)
}

/// The first enabled instance of effect `id` on `el` (Gold reads only the first).
pub(crate) fn find<'a>(el: &'a Element, id: &str) -> Option<&'a EffectInstance> {
    el.effects.iter().find(|e| e.enabled && e.effect == id)
}

/// The settings of `inst` at `ctx`, in project px.
pub(crate) fn values(inst: &EffectInstance, ctx: EvalCtx) -> BTreeMap<String, Value> {
    mz_effects::registry()
        .get(&inst.effect)
        .map(|d| d.values(inst, ctx, 1.0))
        .unwrap_or_default()
}

/// Time Quantization: the time (ms) the element shows at `t`, stepping Steps/sec times a
/// second and showing the middle of each step (`RenderEnvironmentTimeQuant.getTime`).
pub(crate) fn quantized_time(el: &Element, t: f64) -> Option<f64> {
    let inst = find(el, TIME_QUANT)?;
    let v = values(inst, el.ctx_at(t));
    let steps = Params(&v).f("stepsPerSecond", 5.0).max(1.0) as f64;
    let step = 1000.0 / steps;
    let q = (t / step).floor() * step + step / 2.0;
    let (start, end) = (el.span.start as f64, el.span.end as f64);
    Some(q.clamp(start, (end - 1.0).max(start)))
}

/// Echo Keyframes: the layer as it was (or will be) Seconds apart, Count times; Behind puts the
/// echoes under the layer, Atop over it.
pub(crate) fn echo_copies(p: &Params<'_>) -> Copies {
    let seconds = p.f("seconds", 0.5);
    let n = p.f("count", 1.0).round().clamp(0.0, 20.0) as usize;
    let alpha = p.f("alpha", 1.0);
    let behind = p.i("mode", 1) == 1;
    let echo = |i: usize| Copy {
        rel: Affine2::IDENTITY,
        alpha: alpha.powi(i as i32),
        tint: 0.0,
        back: seconds * i as f32,
    };
    let mut list: Vec<Copy> = (1..=n).rev().map(echo).collect();
    let layer = echo(0);
    if behind {
        list.push(layer);
    } else {
        list.insert(0, layer);
    }
    Copies {
        list,
        fill: [0.0; 3],
    }
}

/// An effect's evaluated settings with Gold's defaults for anything missing.
pub(crate) struct Params<'a>(pub(crate) &'a BTreeMap<String, Value>);

impl Params<'_> {
    pub(crate) fn f(&self, name: &str, or: f32) -> f32 {
        match self.0.get(name) {
            Some(Value::Float(v)) => *v,
            Some(Value::Int(v)) => *v as f32,
            Some(Value::Bool(b)) => *b as i32 as f32,
            _ => or,
        }
    }

    pub(crate) fn i(&self, name: &str, or: i32) -> i32 {
        match self.0.get(name) {
            Some(Value::Int(v)) => *v,
            Some(Value::Float(v)) => v.round() as i32,
            Some(Value::Bool(b)) => *b as i32,
            _ => or,
        }
    }

    pub(crate) fn b(&self, name: &str, or: bool) -> bool {
        match self.0.get(name) {
            Some(Value::Bool(b)) => *b,
            Some(Value::Int(v)) => *v != 0,
            _ => or,
        }
    }

    pub(crate) fn v2(&self, name: &str, or: [f32; 2]) -> [f32; 2] {
        match self.0.get(name) {
            Some(Value::Vec2(v)) => *v,
            _ => or,
        }
    }

    pub(crate) fn rgba(&self, name: &str, or: [f32; 4]) -> [f32; 4] {
        match self.0.get(name) {
            Some(Value::Vec4(v)) => *v,
            _ => or,
        }
    }
}

/// One copy of the layer: `rel` places it around the layer's anchor (scene px, the anchor at
/// the origin); `tint` is how much of the fill colour replaces its own; `back` is seconds into
/// the past it shows.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Copy {
    pub(crate) rel: Affine2,
    pub(crate) alpha: f32,
    pub(crate) tint: f32,
    pub(crate) back: f32,
}

/// What a repeat effect draws, bottom first.
#[derive(Clone, Debug, PartialEq)]
pub(crate) struct Copies {
    pub(crate) list: Vec<Copy>,
    /// Straight RGB of the fill colour.
    pub(crate) fill: [f32; 3],
}

/// The shared range settings of the repeat effects.
pub(crate) fn repeat_stagger(p: &Params<'_>) -> Stagger {
    Stagger {
        start: p.f("start", 0.0),
        end: p.f("end", 1.0),
        phase: p.f("phase", 0.0),
        ease_in: p.f("easeIn", 0.0),
        ease_out: p.f("easeOut", 0.0),
        overlap: p.f("overlap", 0.0),
        shape: Shape::repeat(p.i("shape", 0)),
        invert: p.b("invert", false),
        shuffle: p
            .b("randomOrder", false)
            .then(|| shuffle_seed(p.f("seed", 0.0), REPEAT_SEED)),
    }
}

/// How much fill colour a copy at range amount `v` takes for the Blend setting (0..2): Gold's
/// `computeRepeatBlend` gives a from..to range that the amount moves along.
pub(crate) fn blend_amount(blend: f32, v: f32) -> f32 {
    let (from, to) = if blend <= 0.0 {
        (0.0, 0.0)
    } else if blend <= 1.0 {
        (0.0, blend)
    } else {
        ((blend - 1.0).min(1.0), 1.0)
    };
    from + (to - from) * v
}

/// A point on another layer's outline, in scene px: position and direction of travel.
pub(crate) type PathAt<'a> = &'a dyn Fn(f32) -> Option<([f32; 2], [f32; 2])>;

/// The outline of the layer beneath, for Repeat Along Path.
#[derive(Clone, Copy)]
pub(crate) struct Outline<'a> {
    pub(crate) at: PathAt<'a>,
    pub(crate) closed: bool,
}

#[cfg(test)]
impl Outline<'_> {
    pub(crate) const NONE: Outline<'static> = Outline {
        at: &|_| None,
        closed: false,
    };
}

/// Small deterministic hash to 0..1.
fn hash(a: u32, b: u32) -> f32 {
    let mut h = a
        .wrapping_mul(0x9E37_79B1)
        .wrapping_add(b.wrapping_mul(0x85EB_CA77));
    h ^= h >> 15;
    h = h.wrapping_mul(0x2C1B_3C6D);
    h ^= h >> 12;
    h = h.wrapping_mul(0x297A_2D39);
    h ^= h >> 15;
    (h >> 8) as f32 / (1u32 << 24) as f32
}

/// Smooth value noise in -1..1 along `x`, one stream per `k`.
fn noise(x: f32, k: u32) -> f32 {
    let i = x.floor();
    let t = x - i;
    let s = t * t * (3.0 - 2.0 * t);
    let a = hash(i as i32 as u32, k);
    let b = hash((i as i32 + 1) as u32, k);
    (a + (b - a) * s) * 2.0 - 1.0
}

/// The copies a repeat effect draws (`anchor` is the layer's anchor in scene px; `path` finds
/// points on the layer beneath for Repeat Along Path).
pub(crate) fn repeat_copies(
    id: &str,
    p: &Params<'_>,
    anchor: [f32; 2],
    path: Outline<'_>,
) -> Copies {
    let fill = p.rgba("fillColor", [0.176, 0.118, 0.965, 1.0]);
    let fill = [fill[0], fill[1], fill[2]];
    if id == REPEAT {
        // Each copy is the previous one moved, turned and scaled again (so offsets and angles
        // make spirals); the original stays on top.
        let n = p.f("count", 10.0).round().clamp(0.0, 9999.0) as usize;
        let [ox, oy] = p.v2("offset", [0.0, 0.0]);
        let step = Affine2::translate(ox, oy)
            .then_after(Affine2::rotate_deg(p.f("angle", 0.0)))
            .then_after(Affine2::scale(p.f("scale", 1.0), p.f("scale", 1.0)));
        let (alpha, time) = (p.f("alpha", 1.0), p.f("time", 0.0));
        let mut m = Affine2::IDENTITY;
        let mut list = Vec::with_capacity(n);
        for i in 0..n {
            list.push(Copy {
                rel: m,
                alpha: alpha.powi(i as i32),
                tint: 0.0,
                back: time * i as f32,
            });
            m = step.then_after(m);
        }
        list.reverse();
        return Copies { list, fill };
    }
    let cap = 150.0;
    let count = p.f("count", 5.0).round().clamp(0.0, cap) as usize;
    // Where each copy sits before the range transform: displacement, turn and scale.
    let mut base: Vec<([f32; 2], f32, f32)> = Vec::new();
    match id {
        REPEAT_GRID => {
            let [sx, sy] = p.v2("position", [500.0, 500.0]);
            let stagger = p.f("stagger", 0.0);
            let mid = (count as f32 - 1.0) / 2.0;
            for r in 0..count {
                for c in 0..count {
                    let shift = if r % 2 == 1 { stagger } else { 0.0 };
                    base.push((
                        [(c as f32 - mid) * sx + shift, (r as f32 - mid) * sy],
                        0.0,
                        1.0,
                    ));
                }
            }
        }
        REPEAT_LINE => {
            let [sx, sy] = p.v2("position", [500.0, 0.0]);
            let mid = (count as f32 - 1.0) / 2.0;
            for i in 0..count {
                let k = i as f32 - mid;
                base.push(([k * sx, k * sy], 0.0, 1.0));
            }
        }
        REPEAT_RADIAL => {
            let radius = p.f("radius", 300.0);
            let sweep = p.f("sweep", 360.0);
            let step = if sweep >= 359.999 {
                sweep / count.max(1) as f32
            } else if count > 1 {
                sweep / (count - 1) as f32
            } else {
                0.0
            };
            let (start, orient) = (p.f("startAngle", 0.0), p.f("orientation", 0.0));
            let s = p.f("baseScale", 1.0);
            for i in 0..count {
                let a = start + step * i as f32;
                let r = a.to_radians();
                base.push(([radius * r.sin(), -radius * r.cos()], a + orient, s));
            }
        }
        REPEAT_SCATTER => {
            let radius = p.f("radius", 300.0);
            let evo = p.f("evolution", 0.0) / 10.0;
            let seed = (p.f("scatterSeed", 0.0) * 1000.0) as u32;
            for i in 0..count {
                // A random spot in the circle per copy, wandering smoothly with Evolution.
                let (n, k) = (i as u32, seed.wrapping_mul(31));
                let turn = std::f32::consts::TAU * hash(n, k + 1);
                let r = hash(n, k + 2).sqrt();
                let at = evo + i as f32 * 7.31;
                let mut x = r * turn.cos() + 0.35 * noise(at, k + 3);
                let mut y = r * turn.sin() + 0.35 * noise(at + 101.7, k + 4);
                let len = x.hypot(y);
                if len > 1.0 {
                    x /= len;
                    y /= len;
                }
                base.push(([x * radius, y * radius], 0.0, 1.0));
            }
        }
        REPEAT_PATH => {
            let (a, b) = (p.f("startPos", 0.0), p.f("endPos", 1.0));
            let phase = p.f("pathPhase", 0.0);
            let tangent = p.b("tangent", false);
            // Around a closed outline the last copy would land on the first.
            let full = path.closed && (b - a).abs() >= 0.999;
            for i in 0..count {
                let k = if full {
                    i as f32 / count.max(1) as f32
                } else if count > 1 {
                    i as f32 / (count - 1) as f32
                } else {
                    0.0
                };
                let mut f = a + (b - a) * k + phase;
                if !(0.0..=1.0).contains(&f) {
                    f = f.rem_euclid(1.0);
                }
                if let Some((pt, dir)) = (path.at)(f) {
                    let turn = if tangent {
                        dir[1].atan2(dir[0]).to_degrees()
                    } else {
                        0.0
                    };
                    base.push(([pt[0] - anchor[0], pt[1] - anchor[1]], turn, 1.0));
                }
            }
        }
        _ => {}
    }
    let amounts = repeat_stagger(p).amounts(base.len());
    let [ox, oy] = p.v2("offset", [0.0, 0.0]);
    let (angle, scale, alpha) = (p.f("angle", 0.0), p.f("scale", 1.0), p.f("alpha", 1.0));
    let blend = p.f("blend", 0.0);
    let alternate = p.b("colorAltCopies", false);
    let list = base
        .iter()
        .zip(&amounts)
        .enumerate()
        .map(|(i, ((d, turn, s), &v))| {
            let k = s * (1.0 + (scale - 1.0) * v);
            let tint = if alternate {
                if i % 2 == 1 {
                    blend_amount(blend, 1.0)
                } else {
                    0.0
                }
            } else {
                blend_amount(blend, v)
            };
            Copy {
                rel: Affine2::translate(d[0] + ox * v, d[1] + oy * v)
                    .then_after(Affine2::rotate_deg(turn + angle * v))
                    .then_after(Affine2::scale(k, k)),
                alpha: (1.0 + (alpha - 1.0) * v).clamp(0.0, 1.0),
                tint: tint.clamp(0.0, 1.0),
                back: 0.0,
            }
        })
        .collect();
    Copies { list, fill }
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::Vec2;

    fn params(pairs: &[(&str, Value)]) -> BTreeMap<String, Value> {
        pairs.iter().map(|(k, v)| (k.to_string(), *v)).collect()
    }

    fn origin(c: &Copy) -> Vec2 {
        c.rel.apply(Vec2::ZERO)
    }

    #[test]
    fn grid_line_and_radial_place_their_copies() {
        let none = Outline::NONE;
        let v = params(&[("count", Value::Float(3.0))]);
        let g = repeat_copies(REPEAT_GRID, &Params(&v), [0.0, 0.0], none);
        assert_eq!(g.list.len(), 9);
        assert_eq!(origin(&g.list[0]), Vec2::new(-500.0, -500.0));
        assert_eq!(origin(&g.list[4]), Vec2::new(0.0, 0.0));
        let l = repeat_copies(REPEAT_LINE, &Params(&v), [0.0, 0.0], none);
        assert_eq!(origin(&l.list[2]), Vec2::new(500.0, 0.0));
        let v = params(&[("count", Value::Float(4.0))]);
        let r = repeat_copies(REPEAT_RADIAL, &Params(&v), [0.0, 0.0], none);
        let p1 = origin(&r.list[1]);
        // A quarter turn clockwise from the top: to the right.
        assert!((p1.x - 300.0).abs() < 1e-3 && p1.y.abs() < 1e-3, "{p1:?}");
    }

    #[test]
    fn range_transform_follows_the_stagger() {
        let none = Outline::NONE;
        let v = params(&[
            ("count", Value::Float(5.0)),
            ("position", Value::Vec2([0.0, 0.0])),
            ("alpha", Value::Float(0.0)),
            ("blend", Value::Float(1.0)),
        ]);
        let c = repeat_copies(REPEAT_LINE, &Params(&v), [0.0, 0.0], none);
        // Ramp: later copies are further along, so fainter and more tinted.
        assert!(c.list[0].alpha > c.list[4].alpha);
        assert!(c.list[0].tint < c.list[4].tint);
    }

    #[test]
    fn plain_repeat_spirals_with_the_original_on_top() {
        let none = Outline::NONE;
        let v = params(&[
            ("count", Value::Float(3.0)),
            ("offset", Value::Vec2([10.0, 0.0])),
            ("angle", Value::Float(90.0)),
        ]);
        let c = repeat_copies(REPEAT, &Params(&v), [0.0, 0.0], none);
        assert_eq!(c.list.len(), 3);
        assert_eq!(c.list[2].rel, Affine2::IDENTITY);
        let p = origin(&c.list[0]);
        // Two steps: 10 right, then 10 along the turned axis (down).
        assert!(
            (p.x - 10.0).abs() < 1e-3 && (p.y - 10.0).abs() < 1e-3,
            "{p:?}"
        );
    }

    #[test]
    fn echoes_go_behind_or_atop() {
        let v = params(&[("count", Value::Float(2.0)), ("alpha", Value::Float(0.5))]);
        let c = echo_copies(&Params(&v));
        let backs: Vec<f32> = c.list.iter().map(|c| c.back).collect();
        assert_eq!(backs, [1.0, 0.5, 0.0]);
        assert_eq!(c.list[0].alpha, 0.25);
        let v = params(&[("mode", Value::Int(0))]);
        let c = echo_copies(&Params(&v));
        assert_eq!(c.list[0].back, 0.0);
    }

    #[test]
    fn time_quantization_steps_through_the_middle_of_each_step() {
        use mz_model::content::Content;
        use mz_time::Lifespan;
        let mut e = Element::new("n", Lifespan::new(0, 5000), Content::Null);
        let def = mz_effects::registry().get(TIME_QUANT).unwrap();
        e.effects = vec![mz_effects::default_instance(def)];
        // 5 steps a second: 0..200 ms shows 100 ms.
        assert_eq!(quantized_time(&e, 0.0), Some(100.0));
        assert_eq!(quantized_time(&e, 199.0), Some(100.0));
        assert_eq!(quantized_time(&e, 230.0), Some(300.0));
        e.effects[0].enabled = false;
        assert_eq!(quantized_time(&e, 230.0), None);
    }

    #[test]
    fn path_copies_land_on_the_path() {
        let at: PathAt<'_> = &|f| Some(([f * 100.0, 50.0], [1.0, 0.0]));
        let v = params(&[("count", Value::Float(3.0))]);
        let open = Outline { at, closed: false };
        let c = repeat_copies(REPEAT_PATH, &Params(&v), [10.0, 10.0], open);
        assert_eq!(c.list.len(), 3);
        // An open path: from one end to the other, relative to the anchor.
        assert_eq!(origin(&c.list[2]), Vec2::new(90.0, 40.0));
        let closed = Outline { at, closed: true };
        let c = repeat_copies(REPEAT_PATH, &Params(&v), [10.0, 10.0], closed);
        let p = origin(&c.list[2]);
        assert!((p.x - (200.0 / 3.0 - 10.0)).abs() < 1e-3, "{p:?}");
    }
}
