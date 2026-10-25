use std::collections::{BTreeSet, VecDeque};
use std::sync::Arc;

use mz_model::{Document, Id};

#[derive(Debug, Clone, PartialEq)]
pub enum EditError {
    NotFound(Id),
    Invalid(String),
}

impl std::fmt::Display for EditError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            EditError::NotFound(id) => write!(f, "element {id} not found"),
            EditError::Invalid(m) => f.write_str(m),
        }
    }
}

impl std::error::Error for EditError {}

/// What the user has selected. Restored with undo/redo.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Selection {
    pub elements: BTreeSet<Id>,
    /// The group whose contents are being edited (empty = root scene), outermost first.
    pub scope: Vec<Id>,
}

#[derive(Clone)]
struct Snapshot {
    doc: Arc<Document>,
    selection: Selection,
    label: String,
    cost: usize,
}

/// Labels of the next undo and redo steps, for the UI.
#[derive(Clone, Debug, PartialEq)]
pub struct UndoInfo {
    pub undo: Option<String>,
    pub redo: Option<String>,
    pub depth: usize,
    pub bytes: usize,
}

pub struct Editor {
    doc: Arc<Document>,
    selection: Selection,
    past: VecDeque<Snapshot>,
    future: Vec<Snapshot>,
    budget: usize,
    used: usize,
    coalesce: Option<String>,
    saved_revision: u64,
    clock: Box<dyn Fn() -> i64 + Send>,
}

impl Editor {
    /// `budget` bounds the estimated memory held by undo history (from the device quality policy).
    pub fn new(doc: Document, budget: usize, clock: impl Fn() -> i64 + Send + 'static) -> Self {
        let saved = doc.header.revision;
        Editor {
            doc: Arc::new(doc),
            selection: Selection::default(),
            past: VecDeque::new(),
            future: Vec::new(),
            budget,
            used: 0,
            coalesce: None,
            saved_revision: saved,
            clock: Box::new(clock),
        }
    }

    pub fn document(&self) -> &Arc<Document> {
        &self.doc
    }

    pub fn selection(&self) -> &Selection {
        &self.selection
    }

    pub fn select(&mut self, selection: Selection) {
        self.selection = selection;
        self.coalesce = None;
    }

    /// Runs `f` on a copy of the document. On success the copy becomes current, the revision
    /// increases and the previous state is pushed for undo. On error nothing changes. Scene
    /// lengths are refitted to the content as part of the same step (ADR-0023).
    ///
    /// Successive calls with the same `coalesce` key replace the top undo step instead of adding
    /// one (continuous gestures). Pass `None` for discrete edits.
    pub fn transact<R>(
        &mut self,
        label: &str,
        coalesce: Option<&str>,
        f: impl FnOnce(&mut Document, &mut Selection) -> Result<R, EditError>,
    ) -> Result<R, EditError> {
        let mut next = (*self.doc).clone();
        let mut sel = self.selection.clone();
        let out = f(&mut next, &mut sel)?;
        // Deleting the last clip leaves a project of the standard empty length; a project that
        // was empty already (a font or LUT imported) keeps the length it was created with.
        let emptied = !self.doc.root.elements.is_empty();
        crate::ops::fit_duration(&mut next, emptied.then_some(crate::ops::EMPTY_DURATION));
        next.header.revision = self.doc.header.revision + 1;
        next.header.modified_at = (self.clock)();
        let merging =
            coalesce.is_some() && self.coalesce.as_deref() == coalesce && !self.past.is_empty();
        if !merging {
            let cost = estimate_cost(&self.doc, &next);
            self.past.push_back(Snapshot {
                doc: self.doc.clone(),
                selection: self.selection.clone(),
                label: label.to_owned(),
                cost,
            });
            self.used += cost;
        }
        self.future.clear();
        self.coalesce = coalesce.map(str::to_owned);
        self.doc = Arc::new(next);
        self.selection = sel;
        self.enforce_budget();
        Ok(out)
    }

    /// Ends any coalescing run, so the next edit starts a new undo step (call at gesture end).
    pub fn end_gesture(&mut self) {
        self.coalesce = None;
    }

    pub fn can_undo(&self) -> bool {
        !self.past.is_empty()
    }

    pub fn can_redo(&self) -> bool {
        !self.future.is_empty()
    }

    pub fn undo(&mut self) -> bool {
        let Some(prev) = self.past.pop_back() else {
            return false;
        };
        self.used -= prev.cost;
        let current = Snapshot {
            doc: self.doc.clone(),
            selection: self.selection.clone(),
            label: prev.label.clone(),
            cost: prev.cost,
        };
        self.future.push(current);
        self.restore(prev);
        true
    }

    pub fn redo(&mut self) -> bool {
        let Some(next) = self.future.pop() else {
            return false;
        };
        let back = Snapshot {
            doc: self.doc.clone(),
            selection: self.selection.clone(),
            label: next.label.clone(),
            cost: next.cost,
        };
        self.used += back.cost;
        self.past.push_back(back);
        self.restore(next);
        true
    }

    fn restore(&mut self, s: Snapshot) {
        // Undo/redo is itself a change: the revision keeps increasing so sync never sees time go backwards.
        let mut doc = (*s.doc).clone();
        doc.header.revision = self.doc.header.revision + 1;
        doc.header.modified_at = (self.clock)();
        self.doc = Arc::new(doc);
        self.selection = s.selection;
        self.coalesce = None;
    }

    pub fn undo_info(&self) -> UndoInfo {
        UndoInfo {
            undo: self.past.back().map(|s| s.label.clone()),
            redo: self.future.last().map(|s| s.label.clone()),
            depth: self.past.len(),
            bytes: self.used,
        }
    }

    pub fn set_budget(&mut self, bytes: usize) {
        self.budget = bytes;
        self.enforce_budget();
    }

    fn enforce_budget(&mut self) {
        // Always keep at least one step so the latest edit can be undone.
        while self.used > self.budget && self.past.len() > 1 {
            if let Some(old) = self.past.pop_front() {
                self.used -= old.cost;
            }
        }
    }

    pub fn is_dirty(&self) -> bool {
        self.doc.header.revision != self.saved_revision
    }

    pub fn mark_saved(&mut self, revision: u64) {
        self.saved_revision = revision;
    }

    /// Saves atomically when there are unsaved changes (autosave calls this after edits settle
    /// and when the app goes to the background). Returns whether a write happened.
    pub fn save_if_dirty(
        &mut self,
        path: &std::path::Path,
    ) -> Result<bool, mz_format::FormatError> {
        if !self.is_dirty() {
            return Ok(false);
        }
        let doc = self.doc.clone();
        mz_format::fsio::save_project(path, &doc)?;
        self.saved_revision = doc.header.revision;
        Ok(true)
    }
}

/// Approximates the memory a snapshot keeps alive: the serialised size of elements that are not
/// shared with the next state. Unchanged elements are shared through `Arc` and cost nothing.
fn estimate_cost(prev: &Document, next: &Document) -> usize {
    use mz_model::content::Content;
    fn scene_cost(a: &mz_model::Scene, b: &mz_model::Scene) -> usize {
        let mut cost = 64 + a.elements.len() * 8;
        for e in &a.elements {
            match b.elements.iter().find(|x| x.id == e.id) {
                Some(x) if Arc::ptr_eq(x, e) => {}
                Some(x) => {
                    cost += match (&e.content, &x.content) {
                        (Content::Group(g1), Content::Group(g2))
                            if !Arc::ptr_eq(&g1.scene, &g2.scene) =>
                        {
                            scene_cost(&g1.scene, &g2.scene) + 256
                        }
                        _ => serde_json::to_vec(&**e).map(|v| v.len()).unwrap_or(1024),
                    }
                }
                None => cost += serde_json::to_vec(&**e).map(|v| v.len()).unwrap_or(1024),
            }
        }
        cost
    }
    scene_cost(&prev.root, &next.root)
        + if prev.media.len() != next.media.len() {
            prev.media.len() * 256
        } else {
            0
        }
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::fixtures::sample_document;

    fn editor() -> Editor {
        Editor::new(sample_document(), 1 << 20, || 42)
    }

    #[test]
    fn length_is_part_of_the_undo_step() {
        let mut ed = editor();
        let before = ed.document().root.duration;
        ed.transact("Lengthen", None, |d, _| {
            let id = d.root.elements[0].id;
            crate::ops::trim_end(d, id, 25_000)
        })
        .unwrap();
        assert_eq!(ed.document().root.duration, 25_000);
        assert!(ed.undo());
        assert_eq!(ed.document().root.duration, before);
        assert!(ed.redo());
        assert_eq!(ed.document().root.duration, 25_000);
    }

    #[test]
    fn an_empty_project_keeps_its_length_until_it_has_content() {
        let mut doc = sample_document();
        doc.root.elements.clear();
        doc.root.duration = 5_000;
        let mut ed = Editor::new(doc, 1 << 20, || 42);
        // Importing a font or LUT adds no layer: the created length stays.
        ed.transact("Import font", None, |_, _| Ok(())).unwrap();
        assert_eq!(ed.document().root.duration, 5_000);
        // A project that loses its last clip gets the standard empty length.
        let mut ed = editor();
        ed.transact("Delete all", None, |d, _| {
            d.root.elements.clear();
            Ok(())
        })
        .unwrap();
        assert_eq!(ed.document().root.duration, crate::ops::EMPTY_DURATION);
    }

    #[test]
    fn transact_undo_redo() {
        let mut ed = editor();
        let rev0 = ed.document().header.revision;
        ed.transact("Rename", None, |d, _| {
            d.header.title = "A".into();
            Ok(())
        })
        .unwrap();
        assert_eq!(ed.document().header.title, "A");
        assert_eq!(ed.document().header.revision, rev0 + 1);
        assert_eq!(ed.document().header.modified_at, 42);
        assert!(ed.is_dirty());
        assert!(ed.undo());
        assert_eq!(ed.document().header.title, "Fixture");
        assert_eq!(
            ed.document().header.revision,
            rev0 + 2,
            "revision never goes backwards"
        );
        assert_eq!(ed.undo_info().redo.as_deref(), Some("Rename"));
        assert!(ed.redo());
        assert_eq!(ed.document().header.title, "A");
        assert!(!ed.redo());
    }

    #[test]
    fn failed_transaction_changes_nothing() {
        let mut ed = editor();
        let before = ed.document().clone();
        let r: Result<(), _> = ed.transact("Bad", None, |d, _| {
            d.header.title = "changed".into();
            Err(EditError::Invalid("nope".into()))
        });
        assert!(r.is_err());
        assert!(Arc::ptr_eq(ed.document(), &before));
        assert!(!ed.can_undo());
    }

    #[test]
    fn coalesced_drag_is_one_step() {
        let mut ed = editor();
        for i in 0..10 {
            ed.transact("Move", Some("drag"), |d, _| {
                d.header.title = format!("{i}");
                Ok(())
            })
            .unwrap();
        }
        ed.end_gesture();
        ed.transact("Move", Some("drag"), |d, _| {
            d.header.title = "after".into();
            Ok(())
        })
        .unwrap();
        assert_eq!(ed.undo_info().depth, 2);
        ed.undo();
        assert_eq!(ed.document().header.title, "9");
        ed.undo();
        assert_eq!(ed.document().header.title, "Fixture");
    }

    #[test]
    fn new_edit_clears_redo_and_budget_trims_history() {
        let mut ed = Editor::new(sample_document(), 1, || 0);
        for i in 0..5 {
            ed.transact("Edit", None, |d, _| {
                let e = Arc::make_mut(&mut d.root.elements[0]);
                e.name = format!("n{i}");
                Ok(())
            })
            .unwrap();
        }
        assert_eq!(
            ed.undo_info().depth,
            1,
            "tiny budget keeps only the latest step"
        );
        ed.undo();
        assert!(ed.can_redo());
        ed.transact("Other", None, |_, _| Ok(())).unwrap();
        assert!(!ed.can_redo());
    }

    #[test]
    fn undo_restores_selection() {
        let mut ed = editor();
        let id = ed.document().root.elements[0].id;
        ed.transact("Select+edit", None, |_, s| {
            s.elements.insert(id);
            Ok(())
        })
        .unwrap();
        assert!(ed.selection().elements.contains(&id));
        ed.undo();
        assert!(ed.selection().elements.is_empty());
    }

    #[test]
    fn save_if_dirty_writes_once() {
        let dir = std::env::temp_dir().join(format!("mz-edit-save-{}", std::process::id()));
        let path = dir.join("project.json");
        let mut ed = editor();
        ed.transact("Edit", None, |d, _| {
            d.header.title = "saved".into();
            Ok(())
        })
        .unwrap();
        assert!(ed.save_if_dirty(&path).unwrap());
        assert!(!ed.save_if_dirty(&path).unwrap());
        assert_eq!(
            mz_format::fsio::load_project(&path).unwrap().0.header.title,
            "saved"
        );
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn untouched_elements_are_shared() {
        let mut ed = editor();
        let before = ed.document().clone();
        ed.transact("Edit one", None, |d, _| {
            Arc::make_mut(&mut d.root.elements[0]).name = "x".into();
            Ok(())
        })
        .unwrap();
        let after = ed.document();
        assert!(!Arc::ptr_eq(
            &before.root.elements[0],
            &after.root.elements[0]
        ));
        for i in 1..after.root.elements.len() {
            assert!(Arc::ptr_eq(
                &before.root.elements[i],
                &after.root.elements[i]
            ));
        }
    }
}
