//! Checks a decoded document and repairs what can be repaired safely.

use std::collections::{BTreeSet, HashSet};
use std::sync::Arc;

use mz_model::content::Content;
use mz_model::{Document, Id, Scene};

/// Largest scene edge accepted, in px.
pub const MAX_SCENE_EDGE: u32 = 16_384;

#[derive(Clone, Debug, PartialEq)]
pub enum Issue {
    /// An element or effect id appeared twice; the later one got a fresh id.
    DuplicateId { old: Id, new: Id },
    /// An element's end was not after its start; the span was extended to 1 ms.
    EmptySpan { element: Id },
    /// A parent link pointed outside the element's scene or formed a cycle; it was removed.
    BadParent { element: Id, parent: Id },
    /// Referenced media is not in the media table (needs relinking; not repaired).
    MissingMedia { media: Id },
    /// Scene size was out of range and was clamped.
    InvalidSize { scene: Id },
    /// Scene duration was not positive and was reset.
    InvalidDuration { scene: Id },
    /// A clip's in point was negative or its out point was not after it; both were reset.
    BadClipTiming { element: Id },
}

/// Validates `doc`, repairing in place. Returns every problem found.
pub fn validate_and_repair(doc: &mut Document) -> Vec<Issue> {
    let mut issues = Vec::new();
    let mut seen = HashSet::new();
    seen.insert(doc.header.id);
    repair_scene(&mut doc.root, &mut seen, &mut issues);
    let known: BTreeSet<Id> = doc.media.keys().copied().collect();
    for m in doc.referenced_media() {
        if !known.contains(&m) {
            issues.push(Issue::MissingMedia { media: m });
        }
    }
    issues
}

fn fresh(seen: &mut HashSet<Id>, id: &mut Id, issues: &mut Vec<Issue>) {
    if !seen.insert(*id) {
        let new = Id::new();
        issues.push(Issue::DuplicateId { old: *id, new });
        *id = new;
        seen.insert(new);
    }
}

fn repair_scene(scene: &mut Scene, seen: &mut HashSet<Id>, issues: &mut Vec<Issue>) {
    fresh(seen, &mut scene.id, issues);
    if scene.width == 0
        || scene.height == 0
        || scene.width > MAX_SCENE_EDGE
        || scene.height > MAX_SCENE_EDGE
    {
        scene.width = scene.width.clamp(1, MAX_SCENE_EDGE);
        scene.height = scene.height.clamp(1, MAX_SCENE_EDGE);
        issues.push(Issue::InvalidSize { scene: scene.id });
    }
    for el in &mut scene.elements {
        let e = Arc::make_mut(el);
        fresh(seen, &mut e.id, issues);
        for fx in &mut e.effects {
            fresh(seen, &mut fx.id, issues);
        }
        if e.span.end <= e.span.start {
            e.span.end = e.span.start + 1;
            issues.push(Issue::EmptySpan { element: e.id });
        }
        let timing = match &mut e.content {
            Content::Media(m) => Some(&mut m.timing),
            Content::Audio(a) => Some(&mut a.timing),
            Content::Group(g) => Some(&mut g.timing),
            _ => None,
        };
        if let Some(t) = timing {
            if t.in_point < 0 || t.out_point.is_some_and(|o| o <= t.in_point.max(0)) {
                t.in_point = t.in_point.max(0);
                t.out_point = None;
                issues.push(Issue::BadClipTiming { element: e.id });
            }
        }
        if let Content::Group(g) = &mut e.content {
            repair_scene(Arc::make_mut(&mut g.scene), seen, issues);
        }
    }
    if scene.duration <= 0 {
        scene.duration = scene.content_end().max(1000);
        issues.push(Issue::InvalidDuration { scene: scene.id });
    }
    // Parents must live in the same scene and must not form cycles.
    let ids: HashSet<Id> = scene.elements.iter().map(|e| e.id).collect();
    let parent_of = |scene: &Scene, id: Id| scene.get(id).and_then(|e| e.parent);
    for i in 0..scene.elements.len() {
        let (id, parent) = (scene.elements[i].id, scene.elements[i].parent);
        let Some(p) = parent else { continue };
        let mut bad = !ids.contains(&p) || p == id;
        if !bad {
            let mut cur = Some(p);
            let mut steps = 0;
            while let Some(c) = cur {
                if c == id || steps > ids.len() {
                    bad = true;
                    break;
                }
                cur = parent_of(scene, c);
                steps += 1;
            }
        }
        if bad {
            Arc::make_mut(&mut scene.elements[i]).parent = None;
            issues.push(Issue::BadParent {
                element: id,
                parent: p,
            });
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::fixtures::sample_document;

    #[test]
    fn clean_fixture_has_no_issues() {
        let mut doc = sample_document();
        assert_eq!(validate_and_repair(&mut doc), vec![]);
    }

    #[test]
    fn repairs_duplicates_spans_and_parents() {
        let mut doc = sample_document();
        let first = doc.root.elements[0].id;
        {
            let e = Arc::make_mut(&mut doc.root.elements[1]);
            e.id = first;
            e.span.end = e.span.start;
        }
        let a = doc.root.elements[2].id;
        let b = doc.root.elements[3].id;
        Arc::make_mut(&mut doc.root.elements[2]).parent = Some(b);
        Arc::make_mut(&mut doc.root.elements[3]).parent = Some(a);
        Arc::make_mut(&mut doc.root.elements[4]).parent = Some(Id::from_u128(999));
        doc.root.duration = 0;
        let issues = validate_and_repair(&mut doc);
        assert!(issues
            .iter()
            .any(|i| matches!(i, Issue::DuplicateId { old, .. } if *old == first)));
        assert!(issues.iter().any(|i| matches!(i, Issue::EmptySpan { .. })));
        assert_eq!(
            issues
                .iter()
                .filter(|i| matches!(i, Issue::BadParent { .. }))
                .count(),
            2
        );
        assert!(issues
            .iter()
            .any(|i| matches!(i, Issue::InvalidDuration { .. })));
        // Repaired documents validate cleanly.
        assert_eq!(validate_and_repair(&mut doc), vec![]);
        let ids: HashSet<Id> = doc.root.elements.iter().map(|e| e.id).collect();
        assert_eq!(ids.len(), doc.root.elements.len());
    }

    #[test]
    fn repairs_clip_timing_that_ends_before_it_starts() {
        let mut doc = sample_document();
        let i = doc
            .root
            .elements
            .iter()
            .position(|e| matches!(e.content, Content::Media(_)))
            .expect("fixture has media");
        let id = doc.root.elements[i].id;
        if let Content::Media(m) = &mut Arc::make_mut(&mut doc.root.elements[i]).content {
            m.timing.in_point = 400;
            m.timing.out_point = Some(0);
        }
        assert_eq!(
            validate_and_repair(&mut doc),
            vec![Issue::BadClipTiming { element: id }]
        );
        let Content::Media(m) = &doc.root.elements[i].content else {
            unreachable!()
        };
        assert_eq!((m.timing.in_point, m.timing.out_point), (400, None));
    }

    #[test]
    fn reports_missing_media() {
        let mut doc = sample_document();
        doc.media.clear();
        let issues = validate_and_repair(&mut doc);
        assert_eq!(
            issues,
            vec![Issue::MissingMedia {
                media: Id::from_u128(10)
            }]
        );
    }
}
