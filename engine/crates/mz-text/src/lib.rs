//! Text (spec 05 §6.8, 14 §2; ADR-0007).
//!
//! Text is itemized by font coverage (with a fallback chain ending in a colour emoji font) and
//! bidirectional level, shaped with rustybuzz (kerning, ligatures, complex scripts), broken into
//! lines at UAX #14 opportunities, and turned into glyph outlines that join the vector pipeline,
//! so text is sharp at any scale and renders identically on every device.

mod fonts;
mod layout;
mod outline;

pub use fonts::{Face, FaceId, Family, FontError, FontStore, EMOJI, INTER};
pub use layout::{layout, Layout, Line, PositionedGlyph, TextParams};
pub use outline::{glyph_geometries, text_geometry, ColorLayer, GlyphPaint, Rgba, TextGeometry};

/// The UI and default text font (SIL Open Font License; see `assets/fonts/OFL-Inter.txt`).
pub const BUNDLED_INTER: &[u8] = include_bytes!("../../../assets/fonts/Inter.ttf");

/// Colour emoji as COLRv1 vectors (SIL Open Font License; see
/// `assets/fonts/OFL-NotoColorEmoji.txt`), so emoji look the same on every device.
pub const BUNDLED_EMOJI: &[u8] = include_bytes!("../../../assets/fonts/NotoColorEmoji-COLRv1.ttf");
