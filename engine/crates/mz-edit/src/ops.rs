//! Core layer operations, used inside [`Editor::transact`](crate::Editor::transact).

use std::collections::{BTreeSet, HashMap};
use std::sync::Arc;

use mz_model::content::{Content, Geometry, GroupContent, Precompose, Retime};
use mz_model::effect::Param;
use mz_model::interp::Interpolate;
use mz_model::paint::Fill;
use mz_model::track::{Modulate, Track};
use mz_model::{ClipTiming, Document, Element, Id, Scene, Transform, Vec2, Vec3};
use mz_time::{Lifespan, Ms};

use crate::editor::EditError;

/// Shortest allowed element, ms.
pub const MIN_DURATION: Ms = 1;

// ------------------------------------------------------------------ navigation

/// The scene at `scope` (a path of group element ids from the root), for mutation.
pub fn scene_mut<'a>(doc: &'a mut Document, scope: &[Id]) -> Result<&'a mut Scene, EditError> {
    let mut scene = &mut doc.root;
    for gid in scope {
        let idx = scene.index_of(*gid).ok_or(EditError::NotFound(*gid))?;
        let el = Arc::make_mut(&mut scene.elements[idx]);
        match &mut el.content {
            Content::Group(g) => scene = Arc::make_mut(&mut g.scene),
            _ => return Err(EditError::Invalid("scope element is not a group".into())),
        }
    }
    Ok(scene)
}

pub fn scope_of(doc: &Document, id: Id) -> Result<Vec<Id>, EditError> {
    doc.root
        .find_deep(id)
        .map(|(path, _)| path)
        .ok_or(EditError::NotFound(id))
}

pub fn element_mut(doc: &mut Document, id: Id) -> Result<&mut Element, EditError> {
    let scope = scope_of(doc, id)?;
    let scene = scene_mut(doc, &scope)?;
    let idx = scene.index_of(id).ok_or(EditError::NotFound(id))?;
    Ok(Arc::make_mut(&mut scene.elements[idx]))
}

// ------------------------------------------------------------------ track visitor

/// Anything whose keyframe times can be remapped.
pub trait RetimeKeys {
    fn retime_keys(&mut self, f: &dyn Fn(f64) -> f64);
}

impl<T: Interpolate + Modulate> RetimeKeys for Track<T> {
    fn retime_keys(&mut self, f: &dyn Fn(f64) -> f64) {
        self.retime(f);
    }
}

fn fill_tracks(fill: &mut Fill, v: &mut dyn FnMut(&mut dyn RetimeKeys)) {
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

fn param_tracks(p: &mut Param, v: &mut dyn FnMut(&mut dyn RetimeKeys)) {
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
pub fn visit_tracks(el: &mut Element, v: &mut dyn FnMut(&mut dyn RetimeKeys)) {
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
    for fx in &mut el.effects {
        for p in fx.params.values_mut() {
            param_tracks(p, v);
        }
    }
    match &mut el.content {
        Content::Shape(s) => {
            match &mut s.geometry {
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
            }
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

/// Changes an element's span while keeping every keyframe at the same timeline time.
fn respan_keeping_keys(el: &mut Element, new: Lifespan) {
    let old = el.span;
    let (od, nd) = (old.duration() as f64, new.duration() as f64);
    if od > 0.0 && nd > 0.0 && old != new {
        let f = move |p: f64| (old.start as f64 + p * od - new.start as f64) / nd;
        visit_tracks(el, &mut |t| t.retime_keys(&f));
    }
    el.span = new;
}

/// Every clip timing on this element (media, audio, group trims, media fills).
fn clip_timings(el: &mut Element) -> Vec<&mut ClipTiming> {
    let mut out = Vec::new();
    match &mut el.content {
        Content::Media(m) => out.push(&mut m.timing),
        Content::Audio(a) => out.push(&mut a.timing),
        Content::Group(g) if g.retime.method == mz_model::content::RetimeMethod::Off => {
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

/// Moves the media in-point so the frame shown at timeline time `t` stays the same after the
/// clip's start moves to `t`.
fn shift_in_point(timing: &mut ClipTiming, span: Lifespan, t: Ms) {
    let delta_s = (t - span.start) as f64 / 1000.0;
    let media_s = timing.time_map().source_at(delta_s);
    let mut new_in = (media_s * 1000.0).round() as Ms;
    if timing.looped {
        if let Some(out) = timing.out_point {
            let len = (out - timing.in_point).max(1);
            new_in = timing.in_point + (new_in - timing.in_point).rem_euclid(len);
        }
    }
    timing.in_point = new_in.max(0);
}

// ------------------------------------------------------------------ operations

/// Inserts `el` into the scene at `scope` (top of the stack when `index` is `None`).
pub fn add_element(
    doc: &mut Document,
    scope: &[Id],
    index: Option<usize>,
    el: Element,
) -> Result<Id, EditError> {
    let scene = scene_mut(doc, scope)?;
    let id = el.id;
    let at = index
        .unwrap_or(scene.elements.len())
        .min(scene.elements.len());
    scene.elements.insert(at, Arc::new(el));
    Ok(id)
}

/// Removes elements wherever they are; parent links to them are cleared.
pub fn remove_elements(doc: &mut Document, ids: &BTreeSet<Id>) -> Result<(), EditError> {
    for id in ids {
        let scope = scope_of(doc, *id)?;
        let scene = scene_mut(doc, &scope)?;
        scene.elements.retain(|e| e.id != *id);
        for e in &mut scene.elements {
            if e.parent == Some(*id) {
                Arc::make_mut(e).parent = None;
            }
        }
    }
    Ok(())
}

/// Moves an element to `to` in its scene's stack (0 = bottom).
pub fn reorder(doc: &mut Document, id: Id, to: usize) -> Result<(), EditError> {
    let scope = scope_of(doc, id)?;
    let scene = scene_mut(doc, &scope)?;
    let from = scene.index_of(id).ok_or(EditError::NotFound(id))?;
    let el = scene.elements.remove(from);
    let to = to.min(scene.elements.len());
    scene.elements.insert(to, el);
    Ok(())
}

/// Shifts elements in time; keyframes travel with them. Starts are clamped at 0.
pub fn move_by(doc: &mut Document, ids: &BTreeSet<Id>, delta: Ms) -> Result<(), EditError> {
    for id in ids {
        let el = element_mut(doc, *id)?;
        let d = delta.max(-el.span.start);
        el.span = Lifespan::new(el.span.start + d, el.span.end + d);
    }
    Ok(())
}

/// Moves the start edge. Keyframes stay where they are on the timeline and the media keeps
/// showing the same frames at the same timeline times (spec 05 §6.6).
pub fn trim_start(doc: &mut Document, id: Id, new_start: Ms) -> Result<(), EditError> {
    let el = element_mut(doc, id)?;
    let new_start = new_start.max(0);
    if el.span.end - new_start < MIN_DURATION {
        return Err(EditError::Invalid("clip would be shorter than 1 ms".into()));
    }
    let span = el.span;
    for t in clip_timings(el) {
        shift_in_point(t, span, new_start);
    }
    respan_keeping_keys(el, Lifespan::new(new_start, span.end));
    Ok(())
}

/// Moves the end edge, keeping keyframes in place on the timeline.
pub fn trim_end(doc: &mut Document, id: Id, new_end: Ms) -> Result<(), EditError> {
    let el = element_mut(doc, id)?;
    if new_end - el.span.start < MIN_DURATION {
        return Err(EditError::Invalid("clip would be shorter than 1 ms".into()));
    }
    let start = el.span.start;
    respan_keeping_keys(el, Lifespan::new(start, new_end));
    Ok(())
}

/// Splits an element at timeline time `t` into two adjacent elements. Returns the new right part.
pub fn split(doc: &mut Document, id: Id, t: Ms) -> Result<Id, EditError> {
    let scope = scope_of(doc, id)?;
    let scene = scene_mut(doc, &scope)?;
    let idx = scene.index_of(id).ok_or(EditError::NotFound(id))?;
    let original = (*scene.elements[idx]).clone();
    if t - original.span.start < MIN_DURATION || original.span.end - t < MIN_DURATION {
        return Err(EditError::Invalid(
            "split point must be inside the clip".into(),
        ));
    }
    let mut left = original.clone();
    respan_keeping_keys(&mut left, Lifespan::new(original.span.start, t));
    let mut right = fresh_copy(&original, &mut HashMap::new());
    for timing in clip_timings(&mut right) {
        shift_in_point(timing, original.span, t);
    }
    respan_keeping_keys(&mut right, Lifespan::new(t, original.span.end));
    let right_id = right.id;
    scene.elements[idx] = Arc::new(left);
    scene.elements.insert(idx + 1, Arc::new(right));
    Ok(right_id)
}

/// A deep copy with fresh ids for the element, its effects and anything nested inside it.
/// `remap` collects old → new element ids so parent links can follow.
fn fresh_copy(el: &Element, remap: &mut HashMap<Id, Id>) -> Element {
    let mut c = el.clone();
    c.id = Id::new();
    remap.insert(el.id, c.id);
    for fx in &mut c.effects {
        fx.id = Id::new();
    }
    if let Content::Group(g) = &mut c.content {
        let mut inner = (*g.scene).clone();
        inner.id = Id::new();
        let mut inner_map = HashMap::new();
        inner.elements = inner
            .elements
            .iter()
            .map(|e| Arc::new(fresh_copy(e, &mut inner_map)))
            .collect();
        for e in &mut inner.elements {
            if let Some(p) = e.parent.and_then(|p| inner_map.get(&p).copied()) {
                Arc::make_mut(e).parent = Some(p);
            }
        }
        g.scene = Arc::new(inner);
    }
    c
}

/// Duplicates elements just above the originals. Parent links among the duplicated set are
/// remapped to the copies. Returns the new ids in input order.
pub fn duplicate(doc: &mut Document, ids: &[Id]) -> Result<Vec<Id>, EditError> {
    let mut remap = HashMap::new();
    let mut out = Vec::with_capacity(ids.len());
    let mut placed = Vec::new();
    for id in ids {
        let scope = scope_of(doc, *id)?;
        let scene = scene_mut(doc, &scope)?;
        let idx = scene.index_of(*id).ok_or(EditError::NotFound(*id))?;
        let copy = fresh_copy(&scene.elements[idx], &mut remap);
        out.push(copy.id);
        scene.elements.insert(idx + 1, Arc::new(copy));
        placed.push(scope);
    }
    for (new_id, scope) in out.iter().zip(placed) {
        let scene = scene_mut(doc, &scope)?;
        if let Some(i) = scene.index_of(*new_id) {
            if let Some(p) = scene.elements[i]
                .parent
                .and_then(|p| remap.get(&p).copied())
            {
                Arc::make_mut(&mut scene.elements[i]).parent = Some(p);
            }
        }
    }
    Ok(out)
}

/// Moves sibling elements into a new group that covers the same area and time, so nothing
/// visibly changes. Returns the group's id.
pub fn group(doc: &mut Document, ids: &BTreeSet<Id>, name: &str) -> Result<Id, EditError> {
    let first = *ids
        .iter()
        .next()
        .ok_or_else(|| EditError::Invalid("nothing to group".into()))?;
    let scope = scope_of(doc, first)?;
    for id in ids {
        if scope_of(doc, *id)? != scope {
            return Err(EditError::Invalid(
                "grouped elements must be in the same scene".into(),
            ));
        }
    }
    let scene = scene_mut(doc, &scope)?;
    let members: Vec<(usize, Arc<Element>)> = scene
        .elements
        .iter()
        .enumerate()
        .filter(|(_, e)| ids.contains(&e.id))
        .map(|(i, e)| (i, e.clone()))
        .collect();
    let start = members.iter().map(|(_, e)| e.span.start).min().unwrap_or(0);
    let end = members
        .iter()
        .map(|(_, e)| e.span.end)
        .max()
        .unwrap_or(start + 1);
    let top = members.iter().map(|(i, _)| *i).max().unwrap_or(0);
    let mut inner = Scene::new(scene.width, scene.height, scene.frame_rate, end - start);
    inner.background = mz_model::Color::TRANSPARENT;
    inner.name = name.to_owned();
    for (_, e) in &members {
        let mut c = (**e).clone();
        c.span = Lifespan::new(c.span.start - start, c.span.end - start);
        if c.parent.is_some_and(|p| !ids.contains(&p)) {
            c.parent = None;
        }
        inner.elements.push(Arc::new(c));
    }
    let centre = Vec2::new(scene.width as f32 / 2.0, scene.height as f32 / 2.0);
    let mut g = Element::new(
        name,
        Lifespan::new(start, end),
        Content::Group(GroupContent {
            scene: Arc::new(inner),
            precompose: Precompose::Off,
            retime: Retime::default(),
            timing: ClipTiming::default(),
            show_background: false,
        }),
    );
    g.transform = Transform::at(Vec3::new(centre.x, centre.y, 0.0));
    g.transform.anchor = Track::fixed(centre);
    let gid = g.id;
    let removed_below = members.iter().filter(|(i, _)| *i < top).count();
    scene.elements.retain(|e| !ids.contains(&e.id));
    scene.elements.insert(top - removed_below, Arc::new(g));
    for e in &mut scene.elements {
        if e.parent.is_some_and(|p| ids.contains(&p)) {
            Arc::make_mut(e).parent = None;
        }
    }
    Ok(gid)
}

/// Moves a group's children back into its parent scene. Only groups that do not transform,
/// retime or add effects to their children can be ungrouped without changing the picture.
pub fn ungroup(doc: &mut Document, id: Id) -> Result<Vec<Id>, EditError> {
    let scope = scope_of(doc, id)?;
    let scene = scene_mut(doc, &scope)?;
    let idx = scene.index_of(id).ok_or(EditError::NotFound(id))?;
    let el = scene.elements[idx].clone();
    let Content::Group(g) = &el.content else {
        return Err(EditError::Invalid("not a group".into()));
    };
    let tv = el.transform.sample(el.ctx_at(el.span.start as f64));
    let identity = !el.transform.is_animated()
        && (tv.position.xy().x - tv.anchor.x).abs() < 1e-3
        && (tv.position.xy().y - tv.anchor.y).abs() < 1e-3
        && tv.scale == Vec2::ONE
        && tv.rotation == 0.0
        && tv.skew == Vec2::ZERO
        && tv.opacity == 1.0;
    if !identity
        || !el.effects.is_empty()
        || g.retime.method != mz_model::content::RetimeMethod::Off
        || g.timing != ClipTiming::default()
    {
        return Err(EditError::Invalid(
            "only plain groups can be ungrouped".into(),
        ));
    }
    let offset = el.span.start;
    let children: Vec<Arc<Element>> = g
        .scene
        .elements
        .iter()
        .filter_map(|c| {
            // Clip children to the group's span, as the group did.
            let s = (c.span.start + offset).max(el.span.start);
            let e = (c.span.end + offset).min(el.span.end);
            (e - s >= MIN_DURATION).then(|| {
                let mut c2 = (**c).clone();
                let shifted = Lifespan::new(c.span.start + offset, c.span.end + offset);
                c2.span = shifted;
                respan_keeping_keys(&mut c2, Lifespan::new(s, e));
                Arc::new(c2)
            })
        })
        .collect();
    let ids = children.iter().map(|c| c.id).collect();
    scene.elements.splice(idx..=idx, children);
    Ok(ids)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::content::{MediaContent, ShapeContent};
    use mz_model::paint::Fit;
    use mz_model::{EvalCtx, Keyframe, Speed};
    use mz_time::FrameRate;

    fn doc_with(elements: Vec<Element>) -> Document {
        let mut d = Document::new("t", 1000, 1000, FrameRate::FPS_30, 10_000, 0, "dev");
        d.root.elements = elements.into_iter().map(Arc::new).collect();
        d
    }

    fn animated_box(start: Ms, end: Ms) -> Element {
        let mut e = Element::new(
            "box",
            Lifespan::new(start, end),
            Content::Shape(ShapeContent {
                geometry: Geometry::Rect {
                    size: Track::fixed(Vec2::new(10.0, 10.0)),
                    radius: Track::fixed(0.0),
                },
                fill: Fill::None,
            }),
        );
        e.transform.rotation =
            Track::keyed(vec![Keyframe::new(0.0, 0.0), Keyframe::new(1.0, 100.0)]);
        e
    }

    fn rotation_at(doc: &Document, id: Id, t: Ms) -> f32 {
        let (_, e) = doc.root.find_deep(id).unwrap();
        e.transform
            .rotation
            .sample(EvalCtx::new(e.span.fraction(t), 0.0))
    }

    fn video(start: Ms, end: Ms) -> Element {
        Element::new(
            "clip",
            Lifespan::new(start, end),
            Content::Media(MediaContent {
                media: Id::from_u128(1),
                size: Vec2::new(100.0, 100.0),
                fit: Fit::Fill,
                timing: ClipTiming {
                    in_point: 1000,
                    speed: Speed::Constant(2.0),
                    ..Default::default()
                },
                volume: Track::fixed(1.0),
                muted: false,
            }),
        )
    }

    fn media_in(doc: &Document, id: Id) -> Ms {
        match &doc.root.get(id).unwrap().content {
            Content::Media(m) => m.timing.in_point,
            _ => unreachable!(),
        }
    }

    #[test]
    fn trims_keep_keyframes_in_place() {
        let e = animated_box(0, 1000);
        let id = e.id;
        let mut d = doc_with(vec![e]);
        let before = rotation_at(&d, id, 600);
        trim_start(&mut d, id, 200).unwrap();
        trim_end(&mut d, id, 800).unwrap();
        assert!((rotation_at(&d, id, 600) - before).abs() < 1e-3);
        assert_eq!(d.root.get(id).unwrap().span, Lifespan::new(200, 800));
        assert!(trim_end(&mut d, id, 200).is_err());
    }

    #[test]
    fn trim_start_moves_media_in_point_with_speed() {
        let v = video(1000, 5000);
        let id = v.id;
        let mut d = doc_with(vec![v]);
        trim_start(&mut d, id, 1500).unwrap();
        // 500 ms of timeline at 2× = 1000 ms of media.
        assert_eq!(media_in(&d, id), 2000);
    }

    #[test]
    fn split_makes_two_continuous_clips() {
        let v = video(0, 4000);
        let id = v.id;
        let mut d = doc_with(vec![v, animated_box(0, 4000)]);
        let right = split(&mut d, id, 1000).unwrap();
        assert_eq!(d.root.elements.len(), 3);
        assert_eq!(d.root.get(id).unwrap().span, Lifespan::new(0, 1000));
        assert_eq!(d.root.get(right).unwrap().span, Lifespan::new(1000, 4000));
        assert_eq!(media_in(&d, right), 3000);
        assert_eq!(d.root.index_of(right), Some(1));

        let bid = d.root.elements[2].id;
        let r = split(&mut d, bid, 2500).unwrap();
        assert!((rotation_at(&d, bid, 2000) - 50.0).abs() < 1e-3);
        assert!((rotation_at(&d, r, 3000) - 75.0).abs() < 1e-3);
        assert!(split(&mut d, r, 2500).is_err());
    }

    #[test]
    fn split_keeps_a_time_remap_in_place() {
        let mut v = video(0, 4000);
        if let Content::Media(m) = &mut v.content {
            m.timing.remap = Some(Track::keyed(vec![
                mz_model::Keyframe::new(0.0, 0.0),
                mz_model::Keyframe::new(1.0, 4000.0),
            ]));
        }
        let id = v.id;
        let mut d = doc_with(vec![v]);
        let shown = |d: &Document, id: Id, t: f64| match &d.root.get(id).unwrap().content {
            Content::Media(m) => m
                .timing
                .media_time(d.root.get(id).unwrap().span, Some(5000), t),
            _ => unreachable!(),
        };
        let before = shown(&d, id, 3000.0);
        let right = split(&mut d, id, 1000).unwrap();
        assert!((shown(&d, right, 3000.0) - before).abs() < 1e-3);
        assert!((shown(&d, id, 500.0) - 500.0).abs() < 1e-3);
    }

    #[test]
    fn duplicate_remaps_parents_and_ids() {
        let a = animated_box(0, 1000);
        let mut b = animated_box(0, 1000);
        b.parent = Some(a.id);
        let (aid, bid) = (a.id, b.id);
        let mut d = doc_with(vec![a, b]);
        let new = duplicate(&mut d, &[aid, bid]).unwrap();
        assert_eq!(d.root.elements.len(), 4);
        let nb = d.root.get(new[1]).unwrap();
        assert_eq!(nb.parent, Some(new[0]));
        assert_ne!(new[0], aid);
    }

    #[test]
    fn group_and_ungroup_round_trip() {
        let a = animated_box(500, 1500);
        let b = animated_box(1000, 3000);
        let c = animated_box(0, 100);
        let (aid, bid, cid) = (a.id, b.id, c.id);
        let mut d = doc_with(vec![a, c, b]);
        let before = rotation_at(&d, bid, 2000);
        let gid = group(&mut d, &[aid, bid].into_iter().collect(), "G").unwrap();
        assert_eq!(d.root.elements.len(), 2);
        assert_eq!(d.root.elements[0].id, cid);
        let g = d.root.get(gid).unwrap();
        assert_eq!(g.span, Lifespan::new(500, 3000));
        assert!(
            (rotation_at(&d, bid, 1500) - before).abs() < 1e-3,
            "inner times shift by the group start"
        );
        let back = ungroup(&mut d, gid).unwrap();
        assert_eq!(back, vec![aid, bid]);
        assert!((rotation_at(&d, bid, 2000) - before).abs() < 1e-3);
        assert_eq!(d.root.get(aid).unwrap().span, Lifespan::new(500, 1500));
    }

    #[test]
    fn remove_clears_parent_links_and_reorder_moves() {
        let a = animated_box(0, 1000);
        let mut b = animated_box(0, 1000);
        b.parent = Some(a.id);
        let (aid, bid) = (a.id, b.id);
        let mut d = doc_with(vec![a, b, animated_box(0, 10)]);
        reorder(&mut d, bid, 0).unwrap();
        assert_eq!(d.root.elements[0].id, bid);
        remove_elements(&mut d, &[aid].into_iter().collect()).unwrap();
        assert_eq!(d.root.get(bid).unwrap().parent, None);
        move_by(&mut d, &[bid].into_iter().collect(), -500).unwrap();
        assert_eq!(d.root.get(bid).unwrap().span.start, 0);
    }
}
