//! The process-wide font registry: bundled fonts, the platform's fallback fonts for other
//! scripts, and fonts the app registers (downloaded Google Fonts, user imports). The preview and
//! every export render with a snapshot of it.

use std::path::Path;
use std::sync::RwLock;

use mz_model::content::FontSource;
use mz_text::{FontError, FontStore};

static FONTS: RwLock<Option<FontStore>> = RwLock::new(None);

fn init() -> FontStore {
    #[cfg_attr(not(target_os = "android"), allow(unused_mut))]
    let mut s = FontStore::with_bundled();
    #[cfg(target_os = "android")]
    add_system_fallbacks(&mut s, Path::new("/system/fonts"));
    s
}

/// Registers the platform's Noto fonts for scripts the bundled fonts lack (memory-mapped, so
/// they cost no heap). Colour emoji stay bundled so they look the same on every device.
#[cfg_attr(not(target_os = "android"), allow(dead_code))]
fn add_system_fallbacks(s: &mut FontStore, dir: &Path) {
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    let mut files: Vec<_> = entries
        .flatten()
        .map(|e| e.path())
        .filter(|p| {
            let name = p.file_name().and_then(|n| n.to_str()).unwrap_or("");
            (name.starts_with("Noto") || name.starts_with("DroidSansFallback"))
                && !name.contains("Emoji")
                && !name.contains("Serif")
                && (name.contains("-Regular") || name.contains("Fallback") || name.contains("VF"))
                && (name.ends_with(".ttf") || name.ends_with(".otf") || name.ends_with(".ttc"))
        })
        .collect();
    // Script fonts first, the big CJK collections and the catch-all fallback last.
    files.sort_by_key(|p| {
        let n = p.to_string_lossy().to_string();
        (n.contains("CJK") || n.contains("Fallback"), n)
    });
    for f in files {
        let _ = s.add_fallback_file(&f);
    }
}

/// A snapshot of the registry for a renderer.
pub fn current() -> FontStore {
    let mut g = FONTS.write().unwrap_or_else(|p| p.into_inner());
    g.get_or_insert_with(init).clone()
}

/// Registers a font file; returns the family names it adds.
pub fn register(path: &Path, source: FontSource) -> Result<Vec<String>, FontError> {
    let mut g = FONTS.write().unwrap_or_else(|p| p.into_inner());
    let store = g.get_or_insert_with(init);
    let ids = store.register_file(path, source)?;
    let mut names: Vec<String> = ids.iter().map(|&i| store.face(i).family.clone()).collect();
    names.dedup();
    Ok(names)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn registers_files_into_the_shared_store() {
        let dir = std::env::temp_dir().join(format!("mz-ffi-fonts-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let f = dir.join("NotoSansTest-Regular.ttf");
        std::fs::write(&f, mz_text::BUNDLED_INTER).unwrap();
        // A fake system font folder: the Noto file joins the fallback chain.
        let mut s = FontStore::default();
        add_system_fallbacks(&mut s, &dir);
        assert!(s.has_family("Inter"));
        assert_eq!(
            register(&f, FontSource::User).unwrap(),
            vec!["Inter".to_string()]
        );
        assert!(current().has_family("Noto Color Emoji"));
        assert!(register(&dir.join("nope.ttf"), FontSource::User).is_err());
        std::fs::remove_dir_all(dir).unwrap();
    }
}
