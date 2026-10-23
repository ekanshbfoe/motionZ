//! Compact snapshots of the document for the UI (the source of truth stays in Rust).

use std::collections::BTreeSet;

use mz_model::content::Content;
use mz_model::{Document, Element, Id};

#[derive(Clone, Debug, PartialEq)]
pub struct ElementView {
    pub id: String,
    pub name: String,
    /// `shape`, `text`, `media`, `audio`, `drawing`, `group`, `adjustment`, `camera`, `null`.
    pub kind: String,
    pub start_ms: i64,
    pub end_ms: i64,
    pub hidden: bool,
    pub locked: bool,
    pub selected: bool,
    /// Timeline times (ms) of keyframes on any of the element's tracks, sorted and deduplicated.
    pub keyframes_ms: Vec<i64>,
    pub media_id: Option<String>,
    pub text: Option<String>,
}

#[derive(Clone, Debug, PartialEq)]
pub struct DocView {
    pub revision: u64,
    pub title: String,
    pub width: u32,
    pub height: u32,
    pub fps: f64,
    pub duration_ms: i64,
    /// Bottom to top.
    pub elements: Vec<ElementView>,
    pub undo_label: Option<String>,
    pub redo_label: Option<String>,
    pub dirty: bool,
}

fn keyframe_times(e: &Element) -> Vec<i64> {
    let mut set = BTreeSet::new();
    let mut push = |ts: Vec<f64>| {
        for p in ts {
            set.insert(e.span.time_at(p));
        }
    };
    let t = &e.transform;
    push(t.position.keys().iter().map(|k| k.t).collect());
    push(t.anchor.keys().iter().map(|k| k.t).collect());
    push(t.scale.keys().iter().map(|k| k.t).collect());
    push(t.rotation.keys().iter().map(|k| k.t).collect());
    push(t.tilt.keys().iter().map(|k| k.t).collect());
    push(t.skew.keys().iter().map(|k| k.t).collect());
    push(t.opacity.keys().iter().map(|k| k.t).collect());
    match &e.content {
        Content::Text(x) => push(x.style.size.keys().iter().map(|k| k.t).collect()),
        Content::Audio(a) => push(a.volume.keys().iter().map(|k| k.t).collect()),
        Content::Media(m) => push(m.volume.keys().iter().map(|k| k.t).collect()),
        _ => {}
    }
    set.into_iter().collect()
}

pub fn doc_view(doc: &Document, editor: &mz_edit::Editor) -> DocView {
    let sel = &editor.selection().elements;
    let info = editor.undo_info();
    DocView {
        revision: doc.header.revision,
        title: doc.header.title.clone(),
        width: doc.root.width,
        height: doc.root.height,
        fps: doc.root.frame_rate.as_f64(),
        duration_ms: doc.root.duration,
        elements: doc
            .root
            .elements
            .iter()
            .map(|e| ElementView {
                id: e.id.to_string(),
                name: e.name.clone(),
                kind: e.content.kind_name().to_owned(),
                start_ms: e.span.start,
                end_ms: e.span.end,
                hidden: e.hidden,
                locked: e.locked,
                selected: sel.contains(&e.id),
                keyframes_ms: keyframe_times(e),
                media_id: match &e.content {
                    Content::Media(m) => Some(m.media.to_string()),
                    Content::Audio(a) => Some(a.media.to_string()),
                    _ => None,
                },
                text: match &e.content {
                    Content::Text(t) => Some(t.text.clone()),
                    _ => None,
                },
            })
            .collect(),
        undo_label: info.undo,
        redo_label: info.redo,
        dirty: editor.is_dirty(),
    }
}

/// Parses ids sent back from the UI.
pub fn parse_ids(ids: &[String]) -> Result<BTreeSet<Id>, String> {
    ids.iter()
        .map(|s| s.parse::<Id>().map_err(|e| format!("bad id {s}: {e}")))
        .collect()
}
