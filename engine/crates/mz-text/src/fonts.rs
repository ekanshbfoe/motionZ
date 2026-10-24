use std::path::Path;
use std::sync::Arc;

use mz_model::content::{FontRef, FontSource};

/// Font file bytes: owned, or memory-mapped so large files (CJK fallbacks) cost no heap.
pub enum FontData {
    Owned(Vec<u8>),
    Mapped(memmap2::Mmap),
}

impl AsRef<[u8]> for FontData {
    fn as_ref(&self) -> &[u8] {
        match self {
            FontData::Owned(v) => v,
            FontData::Mapped(m) => m,
        }
    }
}

impl std::fmt::Debug for FontData {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "FontData({} bytes)", self.as_ref().len())
    }
}

/// One font face: a file (or one face of a collection) with what its tables say about it.
#[derive(Clone, Debug)]
pub struct Face {
    pub family: String,
    pub italic: bool,
    /// Weights the face covers: a single value, or a range for variable fonts.
    pub weights: (u16, u16),
    pub source: FontSource,
    /// Has `COLR` colour glyphs (emoji).
    pub color: bool,
    data: Arc<FontData>,
    index: u32,
}

impl Face {
    pub fn data(&self) -> &[u8] {
        (*self.data).as_ref()
    }

    /// Index of the face inside a collection (`.ttc`), 0 otherwise.
    pub fn index(&self) -> u32 {
        self.index
    }

    pub fn is_variable_weight(&self) -> bool {
        self.weights.0 != self.weights.1
    }
}

/// A font family as the font browser shows it.
#[derive(Clone, Debug, PartialEq)]
pub struct Family {
    pub name: String,
    pub source: FontSource,
    pub weights: (u16, u16),
    pub has_italic: bool,
}

#[derive(Debug, PartialEq, Eq)]
pub struct FontError(pub String);

impl std::fmt::Display for FontError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for FontError {}

/// Index of a face in a [`FontStore`].
pub type FaceId = usize;

/// Every font the renderer can use, plus the fallback chain for characters a chosen font lacks:
/// Inter, then the colour emoji font, then fallbacks the platform adds (CJK, other scripts).
#[derive(Clone, Debug, Default)]
pub struct FontStore {
    faces: Vec<Face>,
    fallbacks: Vec<FaceId>,
}

/// Bundled family names.
pub const INTER: &str = "Inter";
pub const EMOJI: &str = "Noto Color Emoji";

impl FontStore {
    /// A store with the bundled fonts: Inter and Noto Color Emoji.
    pub fn with_bundled() -> Self {
        let mut s = FontStore::default();
        let inter = s
            .register(crate::BUNDLED_INTER.to_vec(), FontSource::Bundled)
            .expect("bundled Inter parses");
        let emoji = s
            .register(crate::BUNDLED_EMOJI.to_vec(), FontSource::Bundled)
            .expect("bundled emoji font parses");
        s.fallbacks = inter.into_iter().chain(emoji).collect();
        s
    }

    /// Registers every face in `data` (a font or a collection). Returns the new faces' ids.
    pub fn register(
        &mut self,
        data: Vec<u8>,
        source: FontSource,
    ) -> Result<Vec<FaceId>, FontError> {
        self.register_data(Arc::new(FontData::Owned(data)), source)
    }

    /// Registers a font file by mapping it into memory (it must not change while registered).
    pub fn register_file(
        &mut self,
        path: &Path,
        source: FontSource,
    ) -> Result<Vec<FaceId>, FontError> {
        let file =
            std::fs::File::open(path).map_err(|e| FontError(format!("{}: {e}", path.display())))?;
        // SAFETY: font files live in app storage or the read-only system partition; the app
        // replaces them only by writing a new file and registering that.
        let map = unsafe { memmap2::Mmap::map(&file) }
            .map_err(|e| FontError(format!("{}: {e}", path.display())))?;
        self.register_data(Arc::new(FontData::Mapped(map)), source)
    }

    fn register_data(
        &mut self,
        data: Arc<FontData>,
        source: FontSource,
    ) -> Result<Vec<FaceId>, FontError> {
        let bytes: &[u8] = (*data).as_ref();
        let count = ttf_parser::fonts_in_collection(bytes).unwrap_or(1);
        let mut ids = Vec::new();
        for index in 0..count {
            let face = ttf_parser::Face::parse(bytes, index)
                .map_err(|e| FontError(format!("face {index}: {e}")))?;
            let Some(family) = family_name(&face) else {
                continue;
            };
            let weight = face.weight().to_number();
            let weights = face
                .variation_axes()
                .into_iter()
                .find(|a| a.tag == ttf_parser::Tag::from_bytes(b"wght"))
                .map_or((weight, weight), |a| {
                    (a.min_value.round() as u16, a.max_value.round() as u16)
                });
            let f = Face {
                family,
                italic: face.is_italic() || face.is_oblique(),
                weights,
                source,
                color: face.tables().colr.is_some(),
                data: data.clone(),
                index,
            };
            // Re-registering the same face (e.g. after a re-download) replaces it.
            let same = self.faces.iter().position(|o| {
                o.family == f.family && o.italic == f.italic && o.weights == f.weights
            });
            match same {
                Some(i) => {
                    self.faces[i] = f;
                    ids.push(i);
                }
                None => {
                    self.faces.push(f);
                    ids.push(self.faces.len() - 1);
                }
            }
        }
        if ids.is_empty() {
            return Err(FontError("no usable faces".into()));
        }
        Ok(ids)
    }

    /// Appends a font file's faces to the end of the fallback chain (platform fonts for other
    /// scripts).
    pub fn add_fallback_file(&mut self, path: &Path) -> Result<(), FontError> {
        let ids = self.register_file(path, FontSource::Bundled)?;
        for id in ids {
            if !self.fallbacks.contains(&id) {
                self.fallbacks.push(id);
            }
        }
        Ok(())
    }

    pub fn face(&self, id: FaceId) -> &Face {
        &self.faces[id]
    }

    /// The face for `font`: same family with the requested style, the closest weight; then the
    /// family's other style; then Inter.
    pub fn resolve(&self, font: &FontRef) -> Option<FaceId> {
        let score = |f: &Face| {
            let w = font.weight.clamp(f.weights.0, f.weights.1);
            let style = if f.italic == font.italic { 0 } else { 10_000 };
            style + (w as i32 - font.weight as i32).unsigned_abs()
        };
        let best = |family: &str| {
            self.faces
                .iter()
                .enumerate()
                .filter(|(_, f)| f.family.eq_ignore_ascii_case(family))
                .min_by_key(|(_, f)| score(f))
                .map(|(i, _)| i)
        };
        best(&font.family).or_else(|| best(INTER))
    }

    /// Faces to try for a character, in order: `primary`, then the fallback chain.
    pub fn chain(&self, primary: FaceId) -> Vec<FaceId> {
        std::iter::once(primary)
            .chain(self.fallbacks.iter().copied().filter(|&f| f != primary))
            .collect()
    }

    /// The colour emoji face, if bundled.
    pub fn emoji(&self) -> Option<FaceId> {
        self.fallbacks
            .iter()
            .copied()
            .find(|&f| self.faces[f].color)
    }

    /// Families for the font browser, sorted by name.
    pub fn families(&self) -> Vec<Family> {
        let mut out: Vec<Family> = Vec::new();
        for f in &self.faces {
            match out.iter_mut().find(|x| x.name == f.family) {
                Some(x) => {
                    x.weights = (x.weights.0.min(f.weights.0), x.weights.1.max(f.weights.1));
                    x.has_italic |= f.italic;
                }
                None => out.push(Family {
                    name: f.family.clone(),
                    source: f.source,
                    weights: f.weights,
                    has_italic: f.italic,
                }),
            }
        }
        out.sort_by_key(|f| f.name.to_lowercase());
        out
    }

    pub fn has_family(&self, family: &str) -> bool {
        self.faces
            .iter()
            .any(|f| f.family.eq_ignore_ascii_case(family))
    }
}

/// The typographic family name (falling back to the legacy family name).
fn family_name(face: &ttf_parser::Face<'_>) -> Option<String> {
    use ttf_parser::name_id::{FAMILY, TYPOGRAPHIC_FAMILY};
    let names = face.names();
    let find = |id: u16| {
        names
            .into_iter()
            .filter(|n| n.name_id == id && n.is_unicode())
            .find_map(|n| n.to_string())
    };
    find(TYPOGRAPHIC_FAMILY).or_else(|| find(FAMILY))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn font(family: &str, weight: u16, italic: bool) -> FontRef {
        FontRef {
            family: family.into(),
            weight,
            italic,
            ..Default::default()
        }
    }

    #[test]
    fn bundled_faces_have_names_and_ranges() {
        let s = FontStore::with_bundled();
        let fams = s.families();
        let names: Vec<_> = fams.iter().map(|f| f.name.as_str()).collect();
        assert!(names.contains(&INTER), "{names:?}");
        assert!(names.contains(&EMOJI), "{names:?}");
        let inter = fams.iter().find(|f| f.name == INTER).unwrap();
        assert!(
            inter.weights.0 <= 100 && inter.weights.1 >= 900,
            "{:?}",
            inter.weights
        );
        assert!(s.face(s.emoji().unwrap()).color);
    }

    #[test]
    fn resolves_family_case_insensitively_and_falls_back_to_inter() {
        let s = FontStore::with_bundled();
        let inter = s.resolve(&font("inter", 700, false)).unwrap();
        assert_eq!(s.face(inter).family, INTER);
        let missing = s.resolve(&font("Nope Sans", 400, false)).unwrap();
        assert_eq!(missing, inter);
        // The chain starts with the primary face and contains the emoji face once.
        let chain = s.chain(inter);
        assert_eq!(chain[0], inter);
        assert_eq!(chain.iter().filter(|&&f| f == inter).count(), 1);
        assert!(chain.contains(&s.emoji().unwrap()));
    }

    #[test]
    fn registers_mapped_files_and_fallbacks() {
        let dir = std::env::temp_dir().join(format!("mz-fonts-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("inter-copy.ttf");
        std::fs::write(&path, crate::BUNDLED_INTER).unwrap();
        let mut s = FontStore::default();
        s.add_fallback_file(&path).unwrap();
        assert!(s.has_family(INTER));
        let id = s.resolve(&FontRef::default()).unwrap();
        assert_eq!(s.chain(id), vec![id]);
        assert!(s
            .register_file(&dir.join("missing.ttf"), FontSource::User)
            .is_err());
        std::fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn rejects_garbage_and_replaces_reregistered_faces() {
        let mut s = FontStore::with_bundled();
        assert!(s.register(vec![1, 2, 3], FontSource::User).is_err());
        let before = s.families().len();
        let ids = s
            .register(crate::BUNDLED_INTER.to_vec(), FontSource::User)
            .unwrap();
        assert_eq!(s.families().len(), before);
        assert_eq!(s.face(ids[0]).source, FontSource::User);
    }
}
