//! Effect text in the app's language: names, setting labels, choices and presets. Gold's own
//! translations (`effects/gm/l10n/`) come first, then ours (`effects/l10n/`); anything still
//! missing stays English. Both map the English text to its translation.

use std::collections::HashMap;
use std::sync::{OnceLock, RwLock};

macro_rules! tables {
    ($($lang:literal),*) => {
        &[$((
            $lang,
            include_str!(concat!(env!("CARGO_MANIFEST_DIR"), "/../../effects/gm/l10n/", $lang, ".json")),
            include_str!(concat!(env!("CARGO_MANIFEST_DIR"), "/../../effects/l10n/", $lang, ".json")),
        )),*]
    };
}

static SOURCES: &[(&str, &str, &str)] = tables!("de", "es", "fr", "hi", "id", "pt");

type Table = HashMap<String, String>;

fn tables() -> &'static HashMap<&'static str, Table> {
    static ALL: OnceLock<HashMap<&'static str, Table>> = OnceLock::new();
    ALL.get_or_init(|| {
        SOURCES
            .iter()
            .map(|(lang, gold, ours)| {
                let mut t: Table = serde_json::from_str(ours).expect("effects/l10n JSON");
                let gold: Table = serde_json::from_str(gold).expect("effects/gm/l10n JSON");
                t.extend(gold.into_iter().filter(|(_, v)| !v.trim().is_empty()));
                (*lang, t)
            })
            .collect()
    })
}

static LANGUAGE: RwLock<String> = RwLock::new(String::new());

/// Sets the language effect text is shown in (`es`, `pt-BR`, …; English for unknown ones).
pub fn set_language(lang: &str) {
    let base = lang
        .split(['-', '_'])
        .next()
        .unwrap_or("")
        .to_ascii_lowercase();
    *LANGUAGE.write().unwrap_or_else(|e| e.into_inner()) = base;
}

/// The current language's translation of `text`, or `text`.
pub fn tr(text: &str) -> String {
    let lang = LANGUAGE.read().unwrap_or_else(|e| e.into_inner());
    tr_in(&lang, text)
}

/// `text` in `lang`, or `text`.
pub fn tr_in(lang: &str, text: &str) -> String {
    tables()
        .get(lang)
        .and_then(|t| t.get(text))
        .cloned()
        .unwrap_or_else(|| text.to_owned())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn gold_translations_and_english_fallback() {
        assert_eq!(tr_in("es", "Spin to Right"), "Girar a la derecha");
        assert_eq!(tr_in("en", "Spin to Right"), "Spin to Right");
        assert_eq!(tr_in("es", "no such text"), "no such text");
        for (lang, _, ours) in SOURCES {
            let t: Table = serde_json::from_str(ours).unwrap();
            assert!(
                t.values().all(|v| !v.trim().is_empty()),
                "{lang}: empty translation"
            );
        }
    }
}
