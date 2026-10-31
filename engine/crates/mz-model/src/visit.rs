//! Every animatable track of an element, for edits that touch all of them (retiming on trim
//! and split) and for scripts (resolving expressions each frame).

use crate::components::Components;
use crate::content::{Content, Geometry};
use crate::effect::Param;
use crate::element::Element;
use crate::interp::Interpolate;
use crate::paint::Fill;
use crate::timing::ClipTiming;
use crate::track::{EvalCtx, Modulate, Track};

/// A track of any value type.
pub trait AnyTrack {
    fn retime_keys(&mut self, f: &dyn Fn(f64) -> f64);
    fn expression(&self) -> Option<&str>;
    fn set_expression(&mut self, e: Option<String>);
    /// The value at `ctx` (keys and modifiers, not the expression) as numbers.
    fn components_at(&self, ctx: EvalCtx) -> Vec<f64>;
    /// The keyframed value at lifespan fraction `p`, as numbers.
    fn keyframed_components(&self, p: f64) -> Vec<f64>;
    /// Keyframe positions (lifespan fractions).
    fn key_times(&self) -> Vec<f64>;
    /// Moves the keyframe within `tol` of `from` to `to`, replacing one already near `to`;
    /// false when no keyframe is near `from`.
    fn shift_key(&mut self, from: f64, to: f64, tol: f64) -> bool;
    /// Makes the track this fixed value (keys, modifiers and expression dropped); false when
    /// `c` has too few components.
    fn freeze(&mut self, c: &[f64]) -> bool;
}

impl<T: Interpolate + Modulate + Components> AnyTrack for Track<T> {
    fn retime_keys(&mut self, f: &dyn Fn(f64) -> f64) {
        self.retime(f);
    }
    fn expression(&self) -> Option<&str> {
        self.expression.as_deref()
    }
    fn set_expression(&mut self, e: Option<String>) {
        self.expression = e.filter(|e| !e.trim().is_empty());
    }
    fn components_at(&self, ctx: EvalCtx) -> Vec<f64> {
        self.sample(ctx).components()
    }
    fn keyframed_components(&self, p: f64) -> Vec<f64> {
        self.keyframed(p).components()
    }
    fn key_times(&self) -> Vec<f64> {
        self.keys().iter().map(|k| k.t).collect()
    }
    fn shift_key(&mut self, from: f64, to: f64, tol: f64) -> bool {
        let Some(i) = self.key_near(from, tol) else {
            return false;
        };
        let i = match self.key_near(to, tol) {
            Some(j) if j != i => {
                self.remove_key(to, tol);
                if j < i {
                    i - 1
                } else {
                    i
                }
            }
            _ => i,
        };
        self.move_key(i, to);
        true
    }
    fn freeze(&mut self, c: &[f64]) -> bool {
        match T::from_components(c) {
            Some(v) => {
                *self = Track::fixed(v);
                true
            }
            None => false,
        }
    }
}

pub fn fill_tracks(fill: &mut Fill, v: &mut dyn FnMut(&mut dyn AnyTrack)) {
    match fill {
        Fill::Solid { color } => v(color),
        Fill::Gradient(g) => {
            v(&mut g.start);
            v(&mut g.end);
            for s in &mut g.stops {
                v(&mut s.color);
            }
        }
        Fill::None | Fill::Media { .. } => {}
    }
}

pub fn param_tracks(p: &mut Param, v: &mut dyn FnMut(&mut dyn AnyTrack)) {
    match p {
        Param::Float(t) => v(t),
        Param::Color(t) => v(t),
        Param::Vec2(t) => v(t),
        Param::Vec3(t) => v(t),
        Param::Vec4(t) => v(t),
        Param::Quat(t) => v(t),
        _ => {}
    }
}

/// Visits every keyframed track that lives on this element's own timeline. Tracks inside a
/// nested group's scene are on the group's timeline and are not visited.
pub fn visit_tracks(el: &mut Element, v: &mut dyn FnMut(&mut dyn AnyTrack)) {
    let t = &mut el.transform;
    v(&mut t.position);
    v(&mut t.anchor);
    v(&mut t.scale);
    v(&mut t.rotation);
    v(&mut t.tilt);
    v(&mut t.skew);
    v(&mut t.opacity);
    let d = &mut el.decorations;
    if let Some(s) = &mut d.stroke {
        v(&mut s.color);
        v(&mut s.width);
        v(&mut s.dash_offset);
        if let Some(tr) = &mut s.trim {
            v(&mut tr.start);
            v(&mut tr.end);
            v(&mut tr.offset);
        }
    }
    for b in &mut d.borders {
        v(&mut b.color);
        v(&mut b.width);
        v(&mut b.softness);
    }
    if let Some(s) = &mut d.shadow {
        v(&mut s.color);
        v(&mut s.offset);
        v(&mut s.blur);
        v(&mut s.spread);
    }
    if let Some(g) = &mut d.glow {
        v(&mut g.color);
        v(&mut g.radius);
        v(&mut g.intensity);
    }
    if let Some(f) = &mut el.follow {
        v(&mut f.progress);
    }
    for fx in &mut el.effects {
        for p in fx.params.values_mut() {
            param_tracks(p, v);
        }
    }
    match &mut el.content {
        Content::Shape(s) => {
            geometry_tracks(&mut s.geometry, v);
            fill_tracks(&mut s.fill, v);
        }
        Content::Text(t) => {
            v(&mut t.style.size);
            v(&mut t.style.letter_spacing);
            v(&mut t.style.line_spacing);
            fill_tracks(&mut t.fill, v);
            for a in &mut t.animators {
                let sel = &mut a.selector;
                v(&mut sel.start);
                v(&mut sel.end);
                v(&mut sel.offset);
                v(&mut sel.amount);
                let p = &mut a.props;
                if let Some(t) = &mut p.position {
                    v(t);
                }
                for t in [
                    &mut p.scale,
                    &mut p.rotation,
                    &mut p.opacity,
                    &mut p.tracking,
                ]
                .into_iter()
                .flatten()
                {
                    v(t);
                }
                if let Some(t) = &mut p.fill {
                    v(t);
                }
            }
        }
        Content::Media(m) => v(&mut m.volume),
        Content::Audio(a) => v(&mut a.volume),
        Content::Camera(c) => {
            v(&mut c.fov);
            if let Some(f) = &mut c.focus {
                v(&mut f.distance);
                v(&mut f.depth);
                v(&mut f.strength);
            }
            if let Some(f) = &mut c.fog {
                v(&mut f.color);
                v(&mut f.near);
                v(&mut f.far);
            }
        }
        Content::Drawing(_) | Content::Group(_) | Content::Adjustment | Content::Null => {}
    }
    for timing in clip_timings(el) {
        if let Some(r) = &mut timing.remap {
            v(r);
        }
    }
}

/// Every clip timing on this element (media, audio, group trims, media fills).
pub fn clip_timings(el: &mut Element) -> Vec<&mut ClipTiming> {
    let mut out = Vec::new();
    match &mut el.content {
        Content::Media(m) => out.push(&mut m.timing),
        Content::Audio(a) => out.push(&mut a.timing),
        Content::Group(g) if g.retime.method == crate::content::RetimeMethod::Off => {
            out.push(&mut g.timing)
        }
        Content::Shape(s) => {
            if let Fill::Media { timing, .. } = &mut s.fill {
                out.push(timing);
            }
        }
        Content::Text(t) => {
            if let Fill::Media { timing, .. } = &mut t.fill {
                out.push(timing);
            }
        }
        _ => {}
    }
    out
}

/// The tracks of a geometry (a morph's two shapes included).
pub fn geometry_tracks(g: &mut Geometry, v: &mut dyn FnMut(&mut dyn AnyTrack)) {
    match g {
        Geometry::Rect { size, radius } => {
            v(size);
            v(radius);
        }
        Geometry::Ellipse { size } => v(size),
        Geometry::Parametric { params, .. } => {
            for p in params.values_mut() {
                param_tracks(p, v);
            }
        }
        Geometry::Path { contours } => {
            for c in contours {
                for pt in &mut c.points {
                    v(&mut pt.pos);
                    if let Some(h) = &mut pt.handle_in {
                        v(h);
                    }
                    if let Some(h) = &mut pt.handle_out {
                        v(h);
                    }
                }
            }
        }
        Geometry::Morph { from, to, amount } => {
            v(amount);
            geometry_tracks(from, v);
            geometry_tracks(to, v);
        }
    }
}
