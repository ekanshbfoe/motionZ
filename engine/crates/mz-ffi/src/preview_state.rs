//! Process-wide preview state shared by the JNI surface bridge and the Dart API.

use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::{Arc, Mutex, MutexGuard};

use mz_model::{Document, Id};
use mz_player::Player;

#[derive(Default)]
pub struct PreviewState {
    pub player: Option<Player>,
    /// `ANativeWindow*` held while attached (released on detach).
    #[cfg_attr(not(target_os = "android"), allow(dead_code))]
    pub window: usize,
    #[cfg_attr(not(target_os = "android"), allow(dead_code))]
    pub size: (u32, u32),
    pub document: Option<Arc<Document>>,
    /// Decoded-audio caches for the current document's media.
    pub audio_sources: std::collections::HashMap<mz_model::Id, std::path::PathBuf>,
    /// Image and video files for the current document's media.
    pub media_paths: std::collections::HashMap<mz_model::Id, std::path::PathBuf>,
    pub playing: bool,
    pub last_error: Option<String>,
}

static STATE: Mutex<Option<PreviewState>> = Mutex::new(None);

thread_local! {
    /// Set while this thread holds the preview lock (the mutex is not re-entrant).
    static HELD: std::cell::Cell<bool> = const { std::cell::Cell::new(false) };
}

/// Whether the current thread is inside [`with`]; code reachable from inside it must not call
/// it again (that would deadlock).
pub fn held_by_current_thread() -> bool {
    HELD.with(|h| h.get())
}

pub fn with<R>(f: impl FnOnce(&mut PreviewState) -> R) -> R {
    assert!(
        !held_by_current_thread(),
        "preview_state::with re-entered on the same thread"
    );
    let mut g: MutexGuard<'_, Option<PreviewState>> =
        STATE.lock().unwrap_or_else(|p| p.into_inner());
    struct Release;
    impl Drop for Release {
        fn drop(&mut self) {
            HELD.with(|h| h.set(false));
        }
    }
    HELD.with(|h| h.set(true));
    let _release = Release;
    f(g.get_or_insert_with(PreviewState::default))
}

/// Shows an edited document: the media tables go to the player only when they changed, since
/// each one makes it revisit its decoders and restart audio. Returns which tables were sent.
pub fn update(
    s: &mut PreviewState,
    doc: Arc<Document>,
    media: HashMap<Id, PathBuf>,
    audio: HashMap<Id, PathBuf>,
) -> (bool, bool) {
    let media_changed = media != s.media_paths;
    let audio_changed = audio != s.audio_sources;
    s.document = Some(doc.clone());
    s.media_paths = media;
    s.audio_sources = audio;
    if let Some(p) = &s.player {
        let _ = p.set_document(doc);
        if media_changed {
            let _ = p.set_media_paths(s.media_paths.clone());
        }
        if audio_changed {
            let _ = p.set_audio_sources(s.audio_sources.clone());
        }
    }
    (media_changed, audio_changed)
}

/// Pushes the current document and play state to a freshly started player.
pub fn sync_player(s: &PreviewState) {
    if let Some(p) = &s.player {
        if let Some(d) = &s.document {
            let _ = p.set_document(d.clone());
        }
        let _ = p.set_media_paths(s.media_paths.clone());
        let _ = p.set_audio_sources(s.audio_sources.clone());
        let _ = p.set_fonts(crate::fonts_state::current());
        let _ = if s.playing { p.play() } else { p.pause() };
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn media_tables_are_sent_only_when_they_change() {
        let mut s = PreviewState::default();
        let doc = Arc::new(Document::new(
            "P",
            100,
            100,
            mz_time::FrameRate::FPS_30,
            1000,
            0,
            "dev",
        ));
        let media = HashMap::from([(Id::from_u128(1), PathBuf::from("a.mp4"))]);
        assert_eq!(
            update(&mut s, doc.clone(), media.clone(), HashMap::new()),
            (true, false)
        );
        assert_eq!(
            update(&mut s, doc.clone(), media, HashMap::new()),
            (false, false)
        );
        let audio = HashMap::from([(Id::from_u128(1), PathBuf::from("a.pcm"))]);
        assert_eq!(update(&mut s, doc, HashMap::new(), audio), (true, true));
    }

    #[test]
    fn tracks_holder_and_releases_on_exit() {
        assert!(!held_by_current_thread());
        with(|_| assert!(held_by_current_thread()));
        assert!(!held_by_current_thread());
        let r = std::panic::catch_unwind(|| with(|_| with(|_| ())));
        assert!(
            r.is_err(),
            "re-entry must fail loudly instead of deadlocking"
        );
        assert!(!held_by_current_thread());
    }
}
