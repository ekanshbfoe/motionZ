//! Gold's experimental part effects (external scripts `com.alightcreative.script.growparts`,
//! `shakeparts` and `morphpath`, whose code the app does not ship in readable form): parts are
//! a text layer's letters, a drawing's strokes, or the whole layer otherwise.

use mz_model::content::{Content, Geometry};
use mz_model::{Affine2, Element, EvalCtx, Scene, Track, Vec2};

use super::{find, values, Params};

pub(crate) const GROW_PARTS: &str = "com.alightcreative.effect.growparts";
pub(crate) const SHAKE_PARTS: &str = "com.alightcreative.effect.shakeparts";
pub(crate) const MORPH_PATH: &str = "com.alightcreative.effect.morphpath";

/// Grow Parts and Shake Parts, resolved for one frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct PartsFx {
    /// Progress and Depth (how many parts grow at once).
    grow: Option<(f32, f32)>,
    /// Magnitude (px) and Evolution.
    shake: Option<(f32, f32)>,
}

impl PartsFx {
    pub(crate) fn of(el: &Element, ctx: EvalCtx) -> Option<PartsFx> {
        let grow = find(el, GROW_PARTS).map(|inst| {
            let v = values(inst, ctx);
            let p = Params(&v);
            (p.f("progress", 0.0), p.f("depth", 1.0))
        });
        let shake = find(el, SHAKE_PARTS).map(|inst| {
            let v = values(inst, ctx);
            let p = Params(&v);
            (p.f("magnitude", 10.0), p.f("evolution", 0.0))
        });
        (grow.is_some() || shake.is_some()).then_some(PartsFx { grow, shake })
    }

    /// Part `i` of `n`, centred on `centre` (local px): grown in turn and shaken.
    pub(crate) fn part(&self, i: usize, n: usize, centre: Vec2) -> Affine2 {
        let mut m = Affine2::IDENTITY;
        if let Some((mag, evo)) = self.shake {
            let at = evo + i as f32 * 13.17;
            let k = i as u32;
            m = Affine2::translate(
                mag * super::noise(at, 2 * k + 101),
                mag * super::noise(at + 57.3, 2 * k + 102),
            );
        }
        if let Some((progress, depth)) = self.grow {
            // Parts start one after another; Depth of them grow at the same time.
            let n = n.max(1) as f32;
            let window = (depth.max(1.0) / n).min(1.0);
            let start = if n > 1.0 {
                i as f32 / (n - 1.0) * (1.0 - window)
            } else {
                0.0
            };
            let g = ((progress - start) / window).clamp(0.0, 1.0);
            let s = 1.0 - (1.0 - g).powi(3);
            m = m
                .then_after(Affine2::translate(centre.x, centre.y))
                .then_after(Affine2::scale(s, s))
                .then_after(Affine2::translate(-centre.x, -centre.y));
        }
        m
    }
}

/// Morph Path: a shape layer's outline turned into the outline of the shape beneath it, by
/// Progress (using the shape morph). True when it changed `el`.
pub(crate) fn morph(el: &mut Element, ctx: EvalCtx, scene: &Scene) -> bool {
    let Some(inst) = find(el, MORPH_PATH) else {
        return false;
    };
    let v = values(inst, ctx);
    let progress = Params(&v).f("progress", 0.0);
    let below = scene
        .elements
        .iter()
        .position(|e| e.id == el.id)
        .and_then(|i| i.checked_sub(1))
        .map(|i| &scene.elements[i]);
    let (Content::Shape(sh), Some(below)) = (&mut el.content, below) else {
        return false;
    };
    let Content::Shape(target) = &below.content else {
        return false;
    };
    sh.geometry = Geometry::Morph {
        from: Box::new(sh.geometry.clone()),
        to: Box::new(target.geometry.clone()),
        amount: Track::fixed(progress),
    };
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parts_grow_in_turn() {
        let fx = PartsFx {
            grow: Some((0.5, 1.0)),
            shake: None,
        };
        let size = |i| fx.part(i, 3, Vec2::ZERO).a;
        // Halfway: the first part is grown, the middle one growing, the last not started.
        assert_eq!(size(0), 1.0);
        assert!(size(1) > 0.0 && size(1) < 1.0);
        assert_eq!(size(2), 0.0);
    }

    #[test]
    fn parts_shake_apart_within_the_magnitude() {
        let fx = PartsFx {
            grow: None,
            shake: Some((10.0, 0.0)),
        };
        let a = fx.part(0, 2, Vec2::ZERO).apply(Vec2::ZERO);
        let b = fx.part(1, 2, Vec2::ZERO).apply(Vec2::ZERO);
        assert_ne!(a, b);
        assert!(a.x.abs() <= 10.0 && a.y.abs() <= 10.0);
    }
}
