//! Text (spec 05 §6.8, 14 §2; ADR-0007).
//!
//! Text is shaped with rustybuzz (kerning, ligatures, complex scripts), laid out into lines, and
//! turned into glyph outlines that join the vector pipeline, so text is sharp at any scale and
//! renders identically on every device.

mod fonts;
mod layout;
mod outline;

pub use fonts::{FontKey, FontStore};
pub use layout::{layout, Layout, Line, PositionedGlyph, TextParams};
pub use outline::text_path;

/// The font shipped with the app (SIL Open Font License; see `assets/fonts/OFL-Inter.txt`).
pub const BUNDLED_INTER: &[u8] = include_bytes!("../../../assets/fonts/Inter.ttf");
