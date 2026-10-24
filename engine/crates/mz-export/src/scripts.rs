//! Expressions at export: the same per-frame resolution as the preview, with a looser time
//! budget (export is not real time, and must not fall back where the preview would not).

use std::borrow::Cow;
use std::time::Duration;

use mz_model::Document;
use mz_script::resolve::FrameResolver;
use mz_script::Limits;

pub(crate) fn resolver() -> Option<FrameResolver> {
    FrameResolver::new(Limits {
        memory_bytes: 64 << 20,
        per_call: Duration::from_millis(250),
        ..Limits::default()
    })
    .ok()
}

/// `doc` at `time_ms` with its expressions evaluated.
pub(crate) fn frame<'a>(
    r: &mut Option<FrameResolver>,
    doc: &'a Document,
    time_ms: f64,
) -> Cow<'a, Document> {
    match r.as_mut().and_then(|r| r.resolve(doc, time_ms).document) {
        Some(d) => Cow::Owned(d),
        None => Cow::Borrowed(doc),
    }
}
