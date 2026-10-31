//! Core layer operations, used inside [`Editor::transact`](crate::Editor::transact).

use std::collections::{BTreeSet, HashMap};
use std::sync::Arc;

use mz_model::content::{Content, GroupContent, Precompose, Retime};
use mz_model::track::Track;
pub use mz_model::visit::{clip_timings, visit_tracks, AnyTrack};
use mz_model::{ClipTiming, Document, Element, Id, Scene, Transform, Vec2, Vec3};
use mz_time::{Lifespan, Ms};

use crate::editor::EditError;

/// Shortest allowed element, ms.
pub const MIN_DURATION: Ms = 1;

/// How long an empty project lasts (ADR-0023).
pub const EMPTY_DURATION: Ms = 10_000;

/// Makes every scene last exactly until the end of its last element (ADR-0023). An empty root
/// lasts `empty_root` (its own length when `None`); an empty nested scene keeps its length.
/// Returns whether anything changed.
pub fn fit_duration(doc: &mut Document, empty_root: Option<Ms>) -> bool {
    if !needs_fit(&doc.root, empty_root) {
        return false;
    }
    fit_scene(&mut doc.root, empty_root);
    true
}

fn content_length(scene: &Scene, empty: Option<Ms>) -> Ms {
    let end = if scene.elements.is_empty() {
        empty.unwrap_or(scene.duration)
    } else {
        scene.content_end()
    };
    end.max(MIN_DURATION)
}

fn nested(e: &Element) -> Option<&Scene> {
    match &e.content {
        Content::Group(g) => Some(&g.scene),
        _ => None,
    }
}

fn needs_fit(scene: &Scene, empty: Option<Ms>) -> bool {
    content_length(scene, empty) != scene.duration
        || scene
            .elements
            .iter()
            .any(|e| nested(e).is_some_and(|n| needs_fit(n, None)))
}

fn fit_scene(scene: &mut Scene, empty: Option<Ms>) {
    for e in &mut scene.elements {
        if !nested(e).is_some_and(|n| needs_fit(n, None)) {
            continue;
        }
        // Copy-on-write only the branches that change.
        if let Content::Group(g) = &mut Arc::make_mut(e).content {
            fit_scene(Arc::make_mut(&mut g.scene), None);
        }
    }
    scene.duration = content_length(scene, empty);
}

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

/// Moves the media in-point so the frame shown at timeline time `t` stays the same after the
/// clip's start moves to `t`. A reversed clip plays from its out point backwards, so it is the
/// out point that moves (`media_duration` stands in for a missing one).
fn shift_in_point(timing: &mut ClipTiming, span: Lifespan, t: Ms, media_duration: Option<Ms>) {
    let delta_s = (t - span.start) as f64 / 1000.0;
    let media_s = timing.time_map().source_at(delta_s);
    let mut new_in = (media_s * 1000.0).round() as Ms;
    if timing.reversed && !timing.looped {
        if let Some(out) = timing.out_point.or(media_duration) {
            let played = (new_in - timing.in_point).max(0);
            timing.out_point = Some((out - played).max(timing.in_point + 1));
            return;
        }
    }
    if timing.looped {
        if let Some(out) = timing.out_point {
            let len = (out - timing.in_point).max(1);
            new_in = timing.in_point + (new_in - timing.in_point).rem_euclid(len);
        }
    }
    timing.in_point = new_in.max(0);
}

/// Media lengths by id, taken before the document is borrowed for editing.
fn doc_media(doc: &Document) -> HashMap<Id, Option<Ms>> {
    doc.media
        .iter()
        .map(|(id, m)| (*id, m.duration_ms))
        .collect()
}

/// How long the media (or nested scene) behind a clip runs.
fn media_length(media: &HashMap<Id, Option<Ms>>, el: &Element) -> Option<Ms> {
    match &el.content {
        Content::Media(m) => media.get(&m.media).copied().flatten(),
        Content::Audio(a) => media.get(&a.media).copied().flatten(),
        Content::Group(g) => Some(g.scene.duration),
        _ => None,
    }
}

/// Groups inside groups this deep still save and load: the project format nests a few JSON
/// levels per group, and the reader has a recursion limit.
pub const MAX_NESTING: usize = 16;

fn nesting(scene: &mz_model::Scene) -> usize {
    scene
        .elements
        .iter()
        .filter_map(|e| match &e.content {
            Content::Group(g) => Some(1 + nesting(&g.scene)),
            _ => None,
        })
        .max()
        .unwrap_or(0)
}

/// Refuses an edit that nests groups deeper than [`MAX_NESTING`].
pub fn check_nesting(doc: &Document) -> Result<(), EditError> {
    if nesting(&doc.root) > MAX_NESTING {
        return Err(EditError::Invalid(format!(
            "groups can be nested at most {MAX_NESTING} deep"
        )));
    }
    Ok(())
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
    // The selection moves as one block: it stops when its earliest clip reaches 0, so the
    // clips keep their spacing.
    let mut earliest = Ms::MAX;
    for id in ids {
        earliest = earliest.min(element_mut(doc, *id)?.span.start);
    }
    let d = delta.max(-earliest);
    for id in ids {
        let el = element_mut(doc, *id)?;
        el.span = Lifespan::new(el.span.start + d, el.span.end + d);
    }
    Ok(())
}

/// Moves the start edge. Keyframes stay where they are on the timeline and the media keeps
/// showing the same frames at the same timeline times (spec 05 §6.6).
pub fn trim_start(doc: &mut Document, id: Id, new_start: Ms) -> Result<(), EditError> {
    let media_table = doc_media(doc);
    let el = element_mut(doc, id)?;
    let new_start = new_start.max(0);
    if el.span.end - new_start < MIN_DURATION {
        return Err(EditError::Invalid("clip would be shorter than 1 ms".into()));
    }
    let span = el.span;
    let media = media_length(&media_table, el);
    for t in clip_timings(el) {
        shift_in_point(t, span, new_start, media);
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
    let media_table = doc_media(doc);
    let scope = scope_of(doc, id)?;
    let scene = scene_mut(doc, &scope)?;
    let idx = scene.index_of(id).ok_or(EditError::NotFound(id))?;
    let original = (*scene.elements[idx]).clone();
    // Loop, stretch, freeze and blank timing run from the group's own start: a right half
    // would start the nested scene over at the cut.
    if let Content::Group(g) = &original.content {
        if g.retime.method != mz_model::content::RetimeMethod::Off {
            return Err(EditError::Invalid(
                "a group with Loop, Stretch, Freeze or Blank timing cannot be split".into(),
            ));
        }
    }
    if t - original.span.start < MIN_DURATION || original.span.end - t < MIN_DURATION {
        return Err(EditError::Invalid(
            "split point must be inside the clip".into(),
        ));
    }
    let mut left = original.clone();
    respan_keeping_keys(&mut left, Lifespan::new(original.span.start, t));
    let mut right = fresh_copy(&original, &mut HashMap::new());
    let media = media_length(&media_table, &original);
    for timing in clip_timings(&mut right) {
        shift_in_point(timing, original.span, t, media);
    }
    respan_keeping_keys(&mut right, Lifespan::new(t, original.span.end));
    // Both halves stay on the original's timeline row.
    let lane = Some(original.lane.unwrap_or(original.id));
    left.lane = lane;
    right.lane = lane;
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
            remap_links(Arc::make_mut(e), &inner_map);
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
            remap_links(Arc::make_mut(&mut scene.elements[i]), &remap);
        }
    }
    Ok(out)
}

/// Copies of the root layers `ids` (in layer order) as a standalone document: the clipboard,
/// and the body of a saved element. Times start at 0; only the media they use come along.
pub fn clip_document(doc: &Document, ids: &[Id]) -> Result<Document, EditError> {
    let mut d = doc.clone();
    d.root.elements.retain(|e| ids.contains(&e.id));
    let Some(start) = d.root.elements.iter().map(|e| e.span.start).min() else {
        return Err(EditError::Invalid("no layers to copy".into()));
    };
    let all: BTreeSet<Id> = d.root.elements.iter().map(|e| e.id).collect();
    move_by(&mut d, &all, -start)?;
    for e in &mut d.root.elements {
        // A parent left behind is not in the copy.
        if e.parent.is_some_and(|p| !all.contains(&p)) {
            Arc::make_mut(e).parent = None;
        }
    }
    let used = d.referenced_media();
    d.media.retain(|id, _| used.contains(id));
    fit_duration(&mut d, None);
    Ok(d)
}

/// Pastes a clipboard document's layers on top of the root scene, starting at `at`, with fresh
/// ids. Returns the new layers' ids.
pub fn paste(doc: &mut Document, clip: &Document, at: Ms) -> Result<Vec<Id>, EditError> {
    for (id, m) in &clip.media {
        doc.media.entry(*id).or_insert_with(|| m.clone());
    }
    let mut remap = HashMap::new();
    let copies: Vec<Element> = clip
        .root
        .elements
        .iter()
        .map(|e| fresh_copy(e, &mut remap))
        .collect();
    let ids: Vec<Id> = copies.iter().map(|e| e.id).collect();
    for mut e in copies {
        remap_links(&mut e, &remap);
        e.lane = e.lane.and_then(|l| remap.get(&l).copied());
        doc.root.elements.push(Arc::new(e));
    }
    move_by(doc, &ids.iter().copied().collect(), at)?;
    Ok(ids)
}

/// Points a copy's parent and followed path at the copies of those layers, when they were
/// copied too: a copied rider follows the copied path, not the original.
fn remap_links(e: &mut Element, remap: &HashMap<Id, Id>) {
    if let Some(p) = e.parent.and_then(|p| remap.get(&p).copied()) {
        e.parent = Some(p);
    }
    if let Some(f) = &mut e.follow {
        if let Some(p) = remap.get(&f.path) {
            f.path = *p;
        }
    }
}

/// Another document's root scene as a nested scene: a copy with fresh ids throughout, starting
/// at `at`, centred in a `width`×`height` parent and scaled down to fit it (ADR-0020). Media keep
/// their ids; the caller adds the source's media items to the target document.
pub fn nested_copy(source: &Document, at: Ms, width: u32, height: u32) -> Element {
    let scene = &source.root;
    let mut g = Element::new(
        &source.header.title,
        Lifespan::new(at, at + scene.duration.max(MIN_DURATION)),
        Content::Group(GroupContent {
            scene: Arc::new(scene.clone()),
            precompose: Precompose::Off,
            retime: Retime::default(),
            timing: ClipTiming::default(),
            show_background: false,
        }),
    );
    let fit = (width as f32 / scene.width.max(1) as f32)
        .min(height as f32 / scene.height.max(1) as f32)
        .min(1.0);
    // A nested scene's canvas is centred on the group's origin (as the renderer draws it), so
    // the anchor stays at zero.
    g.transform = Transform::at(Vec3::new(width as f32 / 2.0, height as f32 / 2.0, 0.0));
    g.transform.scale = Track::fixed(Vec2::new(fit, fit));
    fresh_copy(&g, &mut HashMap::new())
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
    // The nested canvas is centred on the group's origin (how the renderer, bounds and outlines
    // place it), so a group at the scene centre with no anchor shows its children unmoved.
    g.transform = Transform::at(Vec3::new(centre.x, centre.y, 0.0));
    let gid = g.id;
    let removed_below = members.iter().filter(|(i, _)| *i < top).count();
    scene.elements.retain(|e| !ids.contains(&e.id));
    scene.elements.insert(top - removed_below, Arc::new(g));
    for e in &mut scene.elements {
        if e.parent.is_some_and(|p| ids.contains(&p)) {
            Arc::make_mut(e).parent = None;
        }
    }
    check_nesting(doc)?;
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
    // Children keep their place when the nested canvas (centred on the group's origin) lands
    // exactly on the parent scene: position − anchor is the nested scene's centre.
    let (cx, cy) = (g.scene.width as f32 / 2.0, g.scene.height as f32 / 2.0);
    let identity = !el.transform.is_animated()
        && (tv.position.xy().x - tv.anchor.x - cx).abs() < 1e-3
        && (tv.position.xy().y - tv.anchor.y - cy).abs() < 1e-3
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
    // Layers that followed the group as their parent lose it, as when it is deleted.
    for e in &mut scene.elements {
        if e.parent == Some(id) {
            Arc::make_mut(e).parent = None;
        }
    }
    Ok(ids)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::content::Geometry;
    use mz_model::content::{MediaContent, ShapeContent};
    use mz_model::paint::Fill;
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

    #[test]
    fn length_follows_content_with_no_minimum() {
        let mut d = doc_with(vec![animated_box(0, 25_000)]);
        let id = d.root.elements[0].id;
        assert!(
            fit_duration(&mut d, Some(EMPTY_DURATION)),
            "a clip past the end grows the project"
        );
        assert_eq!(d.root.duration, 25_000);
        assert!(
            !fit_duration(&mut d, Some(EMPTY_DURATION)),
            "nothing to do twice"
        );

        trim_end(&mut d, id, 3_000).unwrap();
        fit_duration(&mut d, Some(EMPTY_DURATION));
        assert_eq!(d.root.duration, 3_000, "no 10 s minimum");

        move_by(&mut d, &BTreeSet::from([id]), 1_500).unwrap();
        fit_duration(&mut d, Some(EMPTY_DURATION));
        assert_eq!(d.root.duration, 4_500);

        remove_elements(&mut d, &BTreeSet::from([id])).unwrap();
        fit_duration(&mut d, Some(EMPTY_DURATION));
        assert_eq!(
            d.root.duration, EMPTY_DURATION,
            "an empty project keeps a timeline"
        );
    }

    #[test]
    fn nested_scenes_fit_their_own_content() {
        let mut d = doc_with(vec![animated_box(1_000, 4_000), animated_box(2_000, 6_000)]);
        let ids: BTreeSet<Id> = d.root.elements.iter().map(|e| e.id).collect();
        let g = group(&mut d, &ids, "g").unwrap();
        fit_duration(&mut d, Some(EMPTY_DURATION));
        let inner = |d: &Document| match &d.root.get(g).unwrap().content {
            Content::Group(c) => c.scene.clone(),
            _ => unreachable!(),
        };
        assert_eq!(inner(&d).duration, 5_000);
        // Lengthen a clip inside the group: its scene grows, the group's own clip does not.
        let child = inner(&d).elements[1].id;
        trim_end(&mut d, child, 9_000).unwrap();
        assert!(fit_duration(&mut d, Some(EMPTY_DURATION)));
        assert_eq!(inner(&d).duration, 9_000);
        assert_eq!(d.root.get(g).unwrap().span, Lifespan::new(1_000, 6_000));
        assert_eq!(d.root.duration, 6_000);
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
        // Both halves share the original's lane, and a second cut keeps it.
        assert_eq!(d.root.get(id).unwrap().lane, Some(id));
        assert_eq!(d.root.get(right).unwrap().lane, Some(id));
        let third = split(&mut d, right, 2000).unwrap();
        assert_eq!(d.root.get(third).unwrap().lane, Some(id));
        d.root.elements.remove(2);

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
    fn ungrouping_frees_layers_parented_to_the_group() {
        let a = animated_box(0, 1000);
        let aid = a.id;
        let mut d = doc_with(vec![a, animated_box(0, 1000)]);
        let g = group(&mut d, &[aid].into(), "G").unwrap();
        let follower = d.root.elements.iter().find(|e| e.id != g).unwrap().id;
        Arc::make_mut(
            d.root
                .elements
                .iter_mut()
                .find(|e| e.id == follower)
                .unwrap(),
        )
        .parent = Some(g);
        ungroup(&mut d, g).unwrap();
        assert_eq!(d.root.get(follower).unwrap().parent, None);
    }

    #[test]
    fn groups_nest_only_as_deep_as_loads_back() {
        let a = animated_box(0, 1000);
        let mut id = a.id;
        let mut d = doc_with(vec![a]);
        for _ in 0..MAX_NESTING {
            id = group(&mut d, &[id].into(), "G").unwrap();
        }
        assert!(matches!(
            group(&mut d, &[id].into(), "G"),
            Err(EditError::Invalid(_))
        ));
        // At the limit the document still encodes and decodes.
        let bytes = mz_format::codec::encode(&d);
        assert!(mz_format::codec::decode(&bytes).is_ok());
    }

    #[test]
    fn a_selection_moves_as_one_block() {
        let (a, b) = (animated_box(0, 1000), animated_box(2000, 3000));
        let (aid, bid) = (a.id, b.id);
        let mut d = doc_with(vec![a, b]);
        move_by(&mut d, &[aid, bid].into(), -1000).unwrap();
        assert_eq!(d.root.get(aid).unwrap().span.start, 0);
        assert_eq!(d.root.get(bid).unwrap().span.start, 2000, "spacing kept");
        move_by(&mut d, &[bid].into(), -1500).unwrap();
        assert_eq!(d.root.get(bid).unwrap().span.start, 500);
    }

    #[test]
    fn retimed_groups_are_not_split() {
        let a = animated_box(0, 2000);
        let aid = a.id;
        let mut d = doc_with(vec![a]);
        let g = group(&mut d, &[aid].into(), "G").unwrap();
        if let Content::Group(gc) = &mut std::sync::Arc::make_mut(&mut d.root.elements[0]).content {
            gc.retime.method = mz_model::content::RetimeMethod::Loop;
        }
        assert!(matches!(split(&mut d, g, 1000), Err(EditError::Invalid(_))));
    }

    #[test]
    fn reversed_clips_split_and_trim_without_a_jump() {
        let mut v = video(0, 4000);
        if let Content::Media(m) = &mut v.content {
            m.timing.reversed = true;
            m.timing.out_point = Some(4000);
        }
        let id = v.id;
        let mut d = doc_with(vec![v]);
        let shown = |d: &Document, id: Id, t: f64| match &d.root.get(id).unwrap().content {
            Content::Media(m) => m
                .timing
                .media_time(d.root.get(id).unwrap().span, Some(5000), t),
            _ => unreachable!(),
        };
        let at = |t| shown(&d, id, t);
        let (before_1500, before_3000) = (at(1500.0), at(3000.0));
        let right = split(&mut d, id, 1000).unwrap();
        assert!((shown(&d, right, 1500.0) - before_1500).abs() < 1e-3);
        assert!((shown(&d, right, 3000.0) - before_3000).abs() < 1e-3);
        let before = shown(&d, right, 3000.0);
        trim_start(&mut d, right, 2000).unwrap();
        assert!((shown(&d, right, 3000.0) - before).abs() < 1e-3);
    }

    #[test]
    fn duplicates_follow_their_own_copied_path() {
        let path = animated_box(0, 1000);
        let mut rider = animated_box(0, 1000);
        rider.follow = Some(mz_model::PathFollow {
            path: path.id,
            progress: Track::fixed(0.0),
            orient: false,
        });
        let (pid, rid) = (path.id, rider.id);
        let mut d = doc_with(vec![path, rider]);
        let new = duplicate(&mut d, &[pid, rid]).unwrap();
        let copy = d.root.get(new[1]).unwrap();
        assert_eq!(copy.follow.as_ref().unwrap().path, new[0]);
        // Copied alone, a rider keeps following the original path.
        let solo = duplicate(&mut d, &[rid]).unwrap();
        assert_eq!(
            d.root.get(solo[0]).unwrap().follow.as_ref().unwrap().path,
            pid
        );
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
        // The renderer centres the nested canvas on the group's origin: children stay put.
        let to_parent = g
            .transform
            .sample(g.ctx_at(500.0))
            .matrix()
            .then_after(mz_model::Affine2::translate(-500.0, -500.0));
        let p = to_parent.apply(Vec2::new(120.0, 340.0));
        assert!(
            (p.x - 120.0).abs() < 1e-3 && (p.y - 340.0).abs() < 1e-3,
            "{p:?}"
        );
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
