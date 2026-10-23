//! Process-wide preview state shared by the JNI surface bridge and the Dart API.

use std::sync::{Arc, Mutex, MutexGuard};

use mz_model::Document;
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

pub fn with<R>(f: impl FnOnce(&mut PreviewState) -> R) -> R {
    let mut g: MutexGuard<'_, Option<PreviewState>> =
        STATE.lock().unwrap_or_else(|p| p.into_inner());
    f(g.get_or_insert_with(PreviewState::default))
}

/// Pushes the current document and play state to a freshly started player.
pub fn sync_player(s: &PreviewState) {
    if let Some(p) = &s.player {
        if let Some(d) = &s.document {
            let _ = p.set_document(d.clone());
        }
        let _ = p.set_media_paths(s.media_paths.clone());
        let _ = p.set_audio_sources(s.audio_sources.clone());
        let _ = if s.playing { p.play() } else { p.pause() };
    }
}
