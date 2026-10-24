//! Fonts from Dart: register downloaded or imported font files and list families.

use std::path::Path;

use anyhow::{anyhow, Result};
use mz_model::content::FontSource;

use crate::{fonts_state, preview_state};

/// A font family for the font browser.
pub struct FontFamily {
    pub name: String,
    /// "bundled", "google" or "user".
    pub source: String,
    pub min_weight: u16,
    pub max_weight: u16,
    pub has_italic: bool,
}

fn source(s: &str) -> FontSource {
    match s {
        "google" => FontSource::Google,
        "user" => FontSource::User,
        _ => FontSource::Bundled,
    }
}

fn source_name(s: FontSource) -> String {
    match s {
        FontSource::Bundled => "bundled",
        FontSource::Google => "google",
        FontSource::User => "user",
    }
    .into()
}

/// Registers a font file (`source`: "google" or "user") and hands the updated fonts to the
/// preview. Returns the family names in the file.
pub fn fonts_register_file(path: String, source_kind: String) -> Result<Vec<String>> {
    let names = fonts_state::register(Path::new(&path), source(&source_kind))
        .map_err(|e| anyhow!("{e}"))?;
    let fonts = fonts_state::current();
    preview_state::with(|s| {
        if let Some(p) = &s.player {
            let _ = p.set_fonts(fonts);
        }
    });
    Ok(names)
}

/// Every registered family, sorted by name.
#[flutter_rust_bridge::frb(sync)]
pub fn fonts_families() -> Vec<FontFamily> {
    fonts_state::current()
        .families()
        .into_iter()
        .map(|f| FontFamily {
            name: f.name,
            source: source_name(f.source),
            min_weight: f.weights.0,
            max_weight: f.weights.1,
            has_italic: f.has_italic,
        })
        .collect()
}
