//! Still images from files (PNG, JPEG, WebP, GIF first frame), decoded once per media id.

use std::collections::HashMap;
use std::path::PathBuf;

use mz_model::Id;
use mz_render::ImageProvider;

/// Decodes images from files on demand. Images larger than `max_edge` are downscaled on load
/// (they could never be displayed sharper than the GPU's texture limit anyway).
pub struct FileImages {
    pub paths: HashMap<Id, PathBuf>,
    pub max_edge: u32,
    pub errors: Vec<String>,
}

impl FileImages {
    pub fn new(paths: HashMap<Id, PathBuf>, max_edge: u32) -> Self {
        FileImages {
            paths,
            max_edge: max_edge.max(64),
            errors: Vec::new(),
        }
    }

    pub fn decode(&mut self, media: Id) -> Option<(u32, u32, Vec<u8>)> {
        let path = self.paths.get(&media)?;
        let img = match image::open(path) {
            Ok(i) => i,
            Err(e) => {
                self.errors.push(format!("{}: {e}", path.display()));
                return None;
            }
        };
        let img = if img.width().max(img.height()) > self.max_edge {
            img.resize(
                self.max_edge,
                self.max_edge,
                image::imageops::FilterType::Lanczos3,
            )
        } else {
            img
        };
        let rgba = img.to_rgba8();
        Some((rgba.width(), rgba.height(), rgba.into_raw()))
    }
}

impl FileImages {
    /// Parses a `.cube` file registered under `media`.
    pub fn load_lut(&mut self, media: Id) -> Option<mz_effects::cube::Lut> {
        let path = self.paths.get(&media)?;
        let parsed = std::fs::read_to_string(path)
            .map_err(|e| e.to_string())
            .and_then(|t| mz_effects::cube::parse(&t));
        match parsed {
            Ok(l) => Some(l),
            Err(e) => {
                self.errors.push(format!("{}: {e}", path.display()));
                None
            }
        }
    }
}

impl ImageProvider for FileImages {
    fn image(&mut self, media: Id) -> Option<(u32, u32, Vec<u8>)> {
        self.decode(media)
    }

    fn lut(&mut self, media: Id) -> Option<mz_effects::cube::Lut> {
        self.load_lut(media)
    }
}

/// Width and height of an image file without decoding its pixels.
pub fn image_size(path: &std::path::Path) -> Option<(u32, u32)> {
    image::image_dimensions(path).ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn decodes_and_downscales() {
        let dir = std::env::temp_dir().join(format!("mz-img-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let p = dir.join("a.png");
        image::RgbaImage::from_fn(300, 100, |x, _| image::Rgba([x as u8, 0, 0, 255]))
            .save(&p)
            .unwrap();
        assert_eq!(image_size(&p), Some((300, 100)));
        let id = Id::from_u128(1);
        let mut f = FileImages::new(HashMap::from([(id, p)]), 150);
        let (w, h, px) = f.image(id).unwrap();
        assert_eq!((w, h), (150, 50));
        assert_eq!(px.len(), 150 * 50 * 4);
        assert!(f.image(Id::from_u128(2)).is_none());
        std::fs::remove_dir_all(dir).unwrap();
    }
}
