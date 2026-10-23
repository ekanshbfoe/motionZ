use std::collections::HashMap;
use std::sync::Arc;

use mz_model::content::FontRef;

/// Identifies loaded font data (one file may serve several weights through variations).
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct FontKey {
    pub family: String,
    pub italic: bool,
}

/// Font files by family. Variable fonts are instanced per weight at shaping time.
#[derive(Clone, Default)]
pub struct FontStore {
    fonts: HashMap<FontKey, Arc<Vec<u8>>>,
}

impl FontStore {
    /// A store holding the bundled Inter.
    pub fn with_bundled() -> Self {
        let mut s = FontStore::default();
        s.insert("Inter", false, crate::BUNDLED_INTER.to_vec());
        s
    }

    pub fn insert(&mut self, family: &str, italic: bool, data: Vec<u8>) {
        self.fonts.insert(
            FontKey {
                family: family.to_owned(),
                italic,
            },
            Arc::new(data),
        );
    }

    /// The best match for `font`: exact family and style, then the family's other style, then Inter.
    pub fn resolve(&self, font: &FontRef) -> Option<Arc<Vec<u8>>> {
        let exact = FontKey {
            family: font.family.clone(),
            italic: font.italic,
        };
        let other = FontKey {
            family: font.family.clone(),
            italic: !font.italic,
        };
        let fallback = FontKey {
            family: "Inter".into(),
            italic: false,
        };
        self.fonts
            .get(&exact)
            .or_else(|| self.fonts.get(&other))
            .or_else(|| self.fonts.get(&fallback))
            .cloned()
    }
}
