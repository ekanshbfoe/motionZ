//! Editing (spec 11 §4, ADR-0009).
//!
//! Every change runs as a transaction on a copy of the immutable document. Elements are shared
//! with `Arc`, so a copy costs one pointer per element plus the path to whatever changed. Each
//! committed transaction becomes an undo snapshot; the stack is bounded by a byte budget, and
//! repeated edits with the same coalescing key (a drag) merge into one step.

mod editor;
pub mod ops;

pub use editor::{EditError, Editor, Selection, UndoInfo};
