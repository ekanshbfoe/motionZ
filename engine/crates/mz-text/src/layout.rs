//! Paragraph layout: font fallback per grapheme, bidirectional runs (UAX #9), shaping per run,
//! line breaking at UAX #14 opportunities, then alignment.

use std::collections::HashMap;

use mz_model::content::TextAlign;
use rustybuzz::{Direction, UnicodeBuffer, Variation};
use unicode_bidi::{BidiInfo, Level};
use unicode_linebreak::{linebreaks, BreakOpportunity};
use unicode_segmentation::UnicodeSegmentation;

use crate::fonts::{FaceId, FontStore};

/// Text style values at one instant.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TextParams {
    /// Font size in px (em height).
    pub size: f32,
    pub weight: u16,
    pub align: TextAlign,
    /// Lines wrap at this width (px); `None` keeps each paragraph on one line.
    pub wrap_width: Option<f32>,
    /// Extra space between characters, in ems.
    pub letter_spacing: f32,
    /// Line height as a multiple of the size.
    pub line_spacing: f32,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PositionedGlyph {
    pub face: FaceId,
    pub id: u16,
    /// Pen position of the glyph origin (baseline), px, in layout space (top-left of the block = 0,0).
    pub x: f32,
    pub y: f32,
    /// Pixels per font unit of this glyph's face.
    pub scale: f32,
    /// Byte index of the source character in the whole text.
    pub cluster: u32,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Line {
    /// In visual order (left to right).
    pub glyphs: Vec<PositionedGlyph>,
    pub width: f32,
    pub baseline: f32,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Layout {
    pub lines: Vec<Line>,
    pub width: f32,
    pub height: f32,
    /// Font size, px.
    pub size: f32,
}

/// A shaped glyph in logical order.
#[derive(Clone, Copy, Debug)]
struct Item {
    face: FaceId,
    id: u16,
    advance: f32,
    dx: f32,
    dy: f32,
    scale: f32,
    /// Byte index in the paragraph.
    cluster: u32,
    level: Level,
    /// First glyph of its cluster (a place a line may break before).
    cluster_start: bool,
    space: bool,
}

/// Characters that never decide a grapheme's font: joiners, variation selectors, tags.
fn ignorable(c: char) -> bool {
    matches!(c, '\u{200C}' | '\u{200D}' | '\u{FE00}'..='\u{FE0F}' | '\u{E0020}'..='\u{E007F}' | '\u{E0100}'..='\u{E01EF}')
}

/// Graphemes that should come from the emoji font when it has them.
fn wants_emoji(g: &str) -> bool {
    g.chars().any(|c| {
        matches!(c,
            '\u{FE0F}' | '\u{200D}' | '\u{20E3}'
            | '\u{1F3FB}'..='\u{1F3FF}'
            | '\u{1F1E6}'..='\u{1F1FF}'
            | '\u{1F000}'..='\u{1FAFF}'
            | '\u{E0020}'..='\u{E007F}')
    }) && !g.contains('\u{FE0E}')
}

/// Parsed faces, created on first use.
struct Faces<'s> {
    store: &'s FontStore,
    parsed: HashMap<FaceId, Option<ttf_parser::Face<'s>>>,
}

impl<'s> Faces<'s> {
    fn get(&mut self, id: FaceId) -> Option<&ttf_parser::Face<'s>> {
        let store = self.store;
        self.parsed
            .entry(id)
            .or_insert_with(|| {
                let f = store.face(id);
                ttf_parser::Face::parse(f.data(), f.index()).ok()
            })
            .as_ref()
    }

    fn covers(&mut self, id: FaceId, g: &str) -> bool {
        let Some(face) = self.get(id) else {
            return false;
        };
        g.chars()
            .filter(|&c| !ignorable(c))
            .all(|c| face.glyph_index(c).is_some())
    }
}

/// The face for each grapheme: the first in the chain that covers it (emoji sequences prefer
/// the emoji font), or `primary` when none does.
fn assign_faces(
    store: &FontStore,
    faces: &mut Faces<'_>,
    primary: FaceId,
    para: &str,
) -> Vec<(usize, usize, FaceId)> {
    let chain = store.chain(primary);
    let emoji = store.emoji();
    let mut out: Vec<(usize, usize, FaceId)> = Vec::new();
    for (start, g) in para.grapheme_indices(true) {
        let end = start + g.len();
        // Spaces always come from the text's own font (emoji fonts have em-wide spaces).
        let pick = match emoji {
            _ if g.chars().all(char::is_whitespace) && faces.covers(primary, g) => primary,
            Some(e) if wants_emoji(g) && faces.covers(e, g) => e,
            _ => chain
                .iter()
                .copied()
                .find(|&f| faces.covers(f, g))
                .unwrap_or(primary),
        };
        out.push((start, end, pick));
    }
    out
}

/// Shapes one run (same face and bidi level) and returns its glyphs in logical order.
#[allow(clippy::too_many_arguments)]
fn shape_run(
    store: &FontStore,
    face_id: FaceId,
    para: &str,
    range: (usize, usize),
    level: Level,
    p: &TextParams,
    spacing: f32,
    out: &mut Vec<Item>,
) {
    let f = store.face(face_id);
    let Some(mut face) = rustybuzz::Face::from_slice(f.data(), f.index()) else {
        return;
    };
    if f.is_variable_weight() {
        face.set_variations(&[Variation {
            tag: ttf_parser::Tag::from_bytes(b"wght"),
            value: p.weight.clamp(f.weights.0, f.weights.1) as f32,
        }]);
    }
    let scale = p.size / face.units_per_em() as f32;
    let mut buf = UnicodeBuffer::new();
    buf.push_str(&para[range.0..range.1]);
    buf.set_direction(if level.is_rtl() {
        Direction::RightToLeft
    } else {
        Direction::LeftToRight
    });
    buf.guess_segment_properties();
    let shaped = rustybuzz::shape(&face, &[], buf);
    let mut run: Vec<Item> = shaped
        .glyph_infos()
        .iter()
        .zip(shaped.glyph_positions())
        .map(|(i, pos)| {
            let cluster = (range.0 + i.cluster as usize) as u32;
            let ch = para[cluster as usize..].chars().next().unwrap_or(' ');
            let advance = pos.x_advance as f32 * scale;
            Item {
                face: face_id,
                id: i.glyph_id as u16,
                // Letter spacing goes after each spacing glyph, not after combining marks.
                advance: if advance != 0.0 {
                    advance + spacing
                } else {
                    0.0
                },
                dx: pos.x_offset as f32 * scale,
                dy: pos.y_offset as f32 * scale,
                scale,
                cluster,
                level,
                cluster_start: false,
                space: ch == ' ' || ch == '\u{3000}' || ch == '\u{A0}',
            }
        })
        .collect();
    if level.is_rtl() {
        run.reverse();
    }
    let mut prev = None;
    for g in &mut run {
        g.cluster_start = prev != Some(g.cluster);
        prev = Some(g.cluster);
    }
    out.extend(run);
}

/// Lays out `text` with `primary` as the chosen face.
pub fn layout(store: &FontStore, primary: FaceId, text: &str, p: TextParams) -> Layout {
    let mut faces = Faces {
        store,
        parsed: HashMap::new(),
    };
    let (ascent, _) = faces.get(primary).map_or((p.size * 0.8, 0.0), |f| {
        let s = p.size / f.units_per_em() as f32;
        (f.ascender() as f32 * s, f.descender() as f32 * s)
    });
    let line_h = p.size * p.line_spacing.max(0.1);
    let spacing = p.letter_spacing * p.size;
    // (line, ends its paragraph)
    let mut lines: Vec<(Line, bool)> = Vec::new();
    for para in text.split('\n') {
        let base = para.as_ptr() as usize - text.as_ptr() as usize;
        let graphemes = assign_faces(store, &mut faces, primary, para);
        let bidi = BidiInfo::new(para, None);
        let level_at = |byte: usize| bidi.levels.get(byte).copied().unwrap_or_else(Level::ltr);
        // Runs: consecutive graphemes with the same face and bidi level.
        let mut items: Vec<Item> = Vec::new();
        let mut i = 0;
        while i < graphemes.len() {
            let (start, _, face) = graphemes[i];
            let level = level_at(start);
            let mut j = i + 1;
            while j < graphemes.len() && graphemes[j].2 == face && level_at(graphemes[j].0) == level
            {
                j += 1;
            }
            let end = graphemes[j - 1].1;
            shape_run(
                store,
                face,
                para,
                (start, end),
                level,
                &p,
                spacing,
                &mut items,
            );
            i = j;
        }
        // Break opportunities (byte offsets a line may start at).
        let breaks: Vec<usize> = linebreaks(para)
            .filter(|(_, o)| matches!(o, BreakOpportunity::Allowed | BreakOpportunity::Mandatory))
            .map(|(b, _)| b)
            .collect();
        let can_break_before =
            |it: &Item| it.cluster_start && breaks.binary_search(&(it.cluster as usize)).is_ok();
        let mut start = 0;
        loop {
            let mut end = items.len();
            if let Some(limit) = p.wrap_width {
                let mut width = 0.0;
                let mut last_break = None;
                for (k, it) in items.iter().enumerate().skip(start) {
                    if k > start && can_break_before(it) {
                        last_break = Some(k);
                    }
                    // Spaces may hang past the edge.
                    if !it.space && width + it.advance > limit && k > start {
                        end = last_break.unwrap_or_else(|| {
                            // No opportunity: break inside the word at a cluster boundary.
                            (start + 1..=k)
                                .rev()
                                .find(|&m| items[m].cluster_start)
                                .unwrap_or(k)
                        });
                        break;
                    }
                    width += it.advance;
                }
            }
            let slice = &items[start..end];
            lines.push((place_line(slice, base), end == items.len()));
            if end >= items.len() {
                break;
            }
            start = end;
        }
    }
    let block_w = p
        .wrap_width
        .unwrap_or_else(|| lines.iter().map(|(l, _)| l.width).fold(0.0, f32::max));
    let n = lines.len();
    let mut out = Vec::with_capacity(n);
    for (li, (mut line, para_end)) in lines.into_iter().enumerate() {
        line.baseline = ascent + li as f32 * line_h;
        let slack = (block_w - line.width).max(0.0);
        let justify = p.align == TextAlign::Justify && !para_end && p.wrap_width.is_some();
        let offset = match p.align {
            TextAlign::Left | TextAlign::Justify => 0.0,
            TextAlign::Center => slack / 2.0,
            TextAlign::Right => slack,
        };
        // Justify widens the gaps at spaces; text without spaces (CJK) spreads between clusters.
        let spaces: Vec<bool> = line
            .glyphs
            .iter()
            .map(|g| is_space_cluster(text, g.cluster))
            .collect();
        let trailing = spaces.iter().rev().take_while(|s| **s).count();
        let usable = line.glyphs.len() - trailing;
        let space_count = spaces[..usable].iter().filter(|s| **s).count();
        let gaps = if space_count > 0 {
            space_count
        } else {
            usable.saturating_sub(1)
        };
        let gap = if justify && gaps > 0 {
            slack / gaps as f32
        } else {
            0.0
        };
        let mut extra = 0.0;
        for (gi, g) in line.glyphs.iter_mut().enumerate() {
            g.x += offset + extra;
            g.y += line.baseline;
            if gi < usable
                && (if space_count > 0 {
                    spaces[gi]
                } else {
                    gi + 1 < usable
                })
            {
                extra += gap;
            }
        }
        out.push(line);
    }
    let height = if n == 0 {
        0.0
    } else {
        (n - 1) as f32 * line_h + p.size * 1.2
    };
    Layout {
        lines: out,
        width: block_w,
        height,
        size: p.size,
    }
}

fn is_space_cluster(text: &str, cluster: u32) -> bool {
    matches!(
        text[cluster as usize..].chars().next(),
        Some(' ' | '\u{3000}' | '\u{A0}')
    )
}

/// Puts a line's logical items into visual order (UAX #9 rule L2) and positions them.
fn place_line(items: &[Item], base: usize) -> Line {
    let mut order: Vec<usize> = (0..items.len()).collect();
    if let Some(max) = items.iter().map(|i| i.level.number()).max() {
        let min_odd = items
            .iter()
            .map(|i| i.level.number())
            .filter(|l| l % 2 == 1)
            .min();
        if let Some(min_odd) = min_odd {
            for lev in (min_odd..=max).rev() {
                let mut k = 0;
                while k < order.len() {
                    if items[order[k]].level.number() >= lev {
                        let s = k;
                        while k < order.len() && items[order[k]].level.number() >= lev {
                            k += 1;
                        }
                        order[s..k].reverse();
                    } else {
                        k += 1;
                    }
                }
            }
        }
    }
    let mut x = 0.0;
    let mut glyphs = Vec::with_capacity(items.len());
    for &i in &order {
        let it = &items[i];
        glyphs.push(PositionedGlyph {
            face: it.face,
            id: it.id,
            x: x + it.dx,
            // Font y points up; layout y points down.
            y: -it.dy,
            scale: it.scale,
            cluster: it.cluster + base as u32,
        });
        x += it.advance;
    }
    // Trailing spaces (in logical order) do not count toward alignment.
    let trailing: f32 = items
        .iter()
        .rev()
        .take_while(|i| i.space)
        .map(|i| i.advance)
        .sum();
    Line {
        glyphs,
        width: (x - trailing).max(0.0),
        baseline: 0.0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::content::FontRef;

    fn params() -> TextParams {
        TextParams {
            size: 40.0,
            weight: 400,
            align: TextAlign::Left,
            wrap_width: None,
            letter_spacing: 0.0,
            line_spacing: 1.2,
        }
    }

    fn lay(text: &str, p: TextParams) -> (FontStore, Layout) {
        let store = FontStore::with_bundled();
        let inter = store.resolve(&FontRef::default()).unwrap();
        let l = layout(&store, inter, text, p);
        (store, l)
    }

    #[test]
    fn shapes_kerned_text_with_positive_width() {
        let (_, l) = lay("Hello", params());
        assert_eq!(l.lines.len(), 1);
        assert_eq!(l.lines[0].glyphs.len(), 5);
        assert!(l.width > 60.0 && l.width < 140.0, "{}", l.width);
        // Bolder weights are wider.
        let (_, bold) = lay(
            "Hello",
            TextParams {
                weight: 800,
                ..params()
            },
        );
        assert!(bold.width > l.width);
    }

    #[test]
    fn wraps_at_spaces_and_respects_newlines() {
        let (_, l) = lay(
            "one two three four\nfive",
            TextParams {
                wrap_width: Some(150.0),
                ..params()
            },
        );
        assert!(l.lines.len() >= 3, "{}", l.lines.len());
        for line in &l.lines {
            assert!(line.width <= 150.0 + 0.5, "{}", line.width);
        }
        assert!(l.lines[1].baseline > l.lines[0].baseline);
    }

    #[test]
    fn long_words_break_inside() {
        let (_, l) = lay(
            "Supercalifragilistic",
            TextParams {
                wrap_width: Some(120.0),
                ..params()
            },
        );
        assert!(l.lines.len() >= 3);
        assert!(l.lines.iter().all(|l| l.width <= 120.5));
    }

    #[test]
    fn alignment_and_justify() {
        let base = TextParams {
            wrap_width: Some(400.0),
            ..params()
        };
        let x = |l: &Layout| l.lines[0].glyphs[0].x;
        let (_, left) = lay("ab", base);
        let (_, right) = lay(
            "ab",
            TextParams {
                align: TextAlign::Right,
                ..base
            },
        );
        let (_, centre) = lay(
            "ab",
            TextParams {
                align: TextAlign::Center,
                ..base
            },
        );
        assert_eq!(x(&left), 0.0);
        assert!((x(&right) - 2.0 * x(&centre)).abs() < 0.01);
        let (_, j) = lay(
            "word word word word word word\nlast line",
            TextParams {
                align: TextAlign::Justify,
                wrap_width: Some(300.0),
                ..params()
            },
        );
        let first = &j.lines[0];
        let last_g = first.glyphs.last().unwrap();
        assert!(
            last_g.x > 200.0,
            "justified first line reaches the right side"
        );
        // Gaps grow only at spaces: letters inside a word keep their spacing.
        let (_, plain) = lay("word", params());
        let w = |l: &Line| l.glyphs[3].x - l.glyphs[0].x;
        assert!((w(first) - w(&plain.lines[0])).abs() < 0.01);
        // The last line of each paragraph stays left aligned.
        let last = j.lines.last().unwrap();
        assert_eq!(last.glyphs[0].x, 0.0);
    }

    #[test]
    fn letter_spacing_widens() {
        let (_, a) = lay("spacing", params());
        let (_, b) = lay(
            "spacing",
            TextParams {
                letter_spacing: 0.2,
                ..params()
            },
        );
        assert!(
            (b.width - a.width - 7.0 * 0.2 * 40.0).abs() < 0.5,
            "{} {}",
            a.width,
            b.width
        );
    }

    #[test]
    fn emoji_fall_back_to_the_colour_font() {
        let text = "Hi 👋🏽 ❤️ 👨‍👩‍👧";
        let (store, l) = lay(text, params());
        let emoji = store.emoji().unwrap();
        let inter = store.resolve(&FontRef::default()).unwrap();
        let glyphs = &l.lines[0].glyphs;
        assert_eq!(glyphs[0].face, inter);
        // Wave + skin tone, heart + VS16 and the family sequence each shape to one emoji glyph;
        // the spaces between them stay in the text font.
        let emoji_glyphs = glyphs.iter().filter(|g| g.face == emoji).count();
        assert_eq!(emoji_glyphs, 3, "{glyphs:?}");
        assert!(glyphs
            .iter()
            .filter(|g| text[g.cluster as usize..].starts_with(' '))
            .all(|g| g.face == inter));
    }

    #[test]
    fn right_to_left_runs_are_reversed_visually() {
        // Hebrew "shalom" between Latin words: logical order differs from visual order.
        let text = "ab שלום cd";
        let store = FontStore::with_bundled();
        let inter = store.resolve(&FontRef::default()).unwrap();
        let l = layout(&store, inter, text, params());
        let clusters: Vec<u32> = l.lines[0].glyphs.iter().map(|g| g.cluster).collect();
        // The Hebrew letters (bytes 3..11) appear with decreasing clusters.
        let heb: Vec<u32> = clusters
            .iter()
            .copied()
            .filter(|c| (3..11).contains(c))
            .collect();
        assert!(heb.len() >= 4, "{clusters:?}");
        assert!(heb.windows(2).all(|w| w[0] > w[1]), "{heb:?}");
        // The Latin words stay left to right.
        assert_eq!(clusters[0], 0);
        assert!(l.lines[0]
            .glyphs
            .windows(2)
            .all(|w| w[1].x >= w[0].x - 0.01));
    }
}
