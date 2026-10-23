use mz_model::content::TextAlign;
use rustybuzz::{Face, UnicodeBuffer, Variation};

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
    pub id: u16,
    /// Pen position of the glyph origin (baseline), px, in layout space (top-left of the block = 0,0).
    pub x: f32,
    pub y: f32,
    /// Byte index of the source character.
    pub cluster: u32,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Line {
    pub glyphs: Vec<PositionedGlyph>,
    pub width: f32,
    pub baseline: f32,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Layout {
    pub lines: Vec<Line>,
    pub width: f32,
    pub height: f32,
    /// Pixels per font unit (for outlines).
    pub scale: f32,
}

struct Shaped {
    id: u16,
    advance: f32,
    cluster: u32,
}

fn shape(face: &Face<'_>, text: &str, scale: f32, letter_spacing: f32) -> Vec<Shaped> {
    let mut buf = UnicodeBuffer::new();
    buf.push_str(text);
    buf.guess_segment_properties();
    let out = rustybuzz::shape(face, &[], buf);
    out.glyph_infos()
        .iter()
        .zip(out.glyph_positions())
        .map(|(i, p)| Shaped {
            id: i.glyph_id as u16,
            advance: p.x_advance as f32 * scale + letter_spacing,
            cluster: i.cluster,
        })
        .collect()
}

fn is_break(c: char) -> bool {
    c == ' '
        || c == '\u{3000}'
        || ('\u{2E80}'..='\u{9FFF}').contains(&c)
        || ('\u{AC00}'..='\u{D7AF}').contains(&c)
}

/// Lays out `text` with font data `font`. Returns `None` if the font cannot be parsed.
pub fn layout(font: &[u8], text: &str, p: TextParams) -> Option<Layout> {
    let mut face = Face::from_slice(font, 0)?;
    face.set_variations(&[Variation {
        tag: ttf_parser::Tag::from_bytes(b"wght"),
        value: p.weight as f32,
    }]);
    let upem = face.units_per_em() as f32;
    let scale = p.size / upem;
    let ascent = face.ascender() as f32 * scale;
    let line_h = p.size * p.line_spacing.max(0.1);
    let spacing = p.letter_spacing * p.size;
    let mut lines = Vec::new();
    for para in text.split('\n') {
        let base = para.as_ptr() as usize - text.as_ptr() as usize;
        let glyphs = shape(&face, para, scale, spacing);
        // Greedy wrap: break after the last opportunity that still fits.
        let mut start = 0;
        while start < glyphs.len() || (start == 0 && glyphs.is_empty()) {
            let mut width = 0.0;
            let mut end = glyphs.len();
            let mut last_break = None;
            for (i, g) in glyphs.iter().enumerate().skip(start) {
                let ch = para[g.cluster as usize..].chars().next().unwrap_or(' ');
                if let Some(limit) = p.wrap_width {
                    if width + g.advance > limit && i > start {
                        end = last_break.map_or(i, |b: usize| b + 1);
                        break;
                    }
                }
                width += g.advance;
                if is_break(ch) {
                    last_break = Some(i);
                }
            }
            let mut x = 0.0;
            let mut line_glyphs = Vec::new();
            for g in &glyphs[start..end] {
                line_glyphs.push(PositionedGlyph {
                    id: g.id,
                    x,
                    y: 0.0,
                    cluster: g.cluster + base as u32,
                });
                x += g.advance;
            }
            // Trailing spaces do not count toward alignment.
            let mut trimmed = x;
            for g in glyphs[start..end].iter().rev() {
                if para[g.cluster as usize..].starts_with(' ') {
                    trimmed -= g.advance;
                } else {
                    break;
                }
            }
            lines.push(Line {
                glyphs: line_glyphs,
                width: trimmed.max(0.0),
                baseline: 0.0,
            });
            if glyphs.is_empty() {
                break;
            }
            start = end;
        }
    }
    let block_w = p
        .wrap_width
        .unwrap_or_else(|| lines.iter().map(|l| l.width).fold(0.0, f32::max));
    let n = lines.len();
    for (li, line) in lines.iter_mut().enumerate() {
        line.baseline = ascent + li as f32 * line_h;
        let slack = (block_w - line.width).max(0.0);
        let last_line_of_para = li + 1 == n;
        let (offset, gap) = match p.align {
            TextAlign::Left => (0.0, 0.0),
            TextAlign::Center => (slack / 2.0, 0.0),
            TextAlign::Right => (slack, 0.0),
            TextAlign::Justify if !last_line_of_para && p.wrap_width.is_some() => {
                let spaces = line.glyphs.len().saturating_sub(1).max(1);
                (0.0, slack / spaces as f32)
            }
            TextAlign::Justify => (0.0, 0.0),
        };
        for (gi, g) in line.glyphs.iter_mut().enumerate() {
            g.x += offset + gap * gi as f32;
            g.y = line.baseline;
        }
    }
    let height = if n == 0 {
        0.0
    } else {
        (n - 1) as f32 * line_h + p.size * 1.2
    };
    Some(Layout {
        lines,
        width: block_w,
        height,
        scale,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::BUNDLED_INTER;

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

    #[test]
    fn shapes_kerned_text_with_positive_width() {
        let l = layout(BUNDLED_INTER, "Hello", params()).unwrap();
        assert_eq!(l.lines.len(), 1);
        assert_eq!(l.lines[0].glyphs.len(), 5);
        assert!(l.width > 60.0 && l.width < 140.0, "{}", l.width);
        // Bolder weights are wider.
        let bold = layout(
            BUNDLED_INTER,
            "Hello",
            TextParams {
                weight: 800,
                ..params()
            },
        )
        .unwrap();
        assert!(bold.width > l.width);
    }

    #[test]
    fn wraps_at_spaces_and_respects_newlines() {
        let l = layout(
            BUNDLED_INTER,
            "one two three four\nfive",
            TextParams {
                wrap_width: Some(150.0),
                ..params()
            },
        )
        .unwrap();
        assert!(l.lines.len() >= 3, "{}", l.lines.len());
        for line in &l.lines {
            assert!(line.width <= 150.0 + 0.5, "{}", line.width);
        }
        assert!(l.lines[1].baseline > l.lines[0].baseline);
    }

    #[test]
    fn alignment_and_justify() {
        let base = TextParams {
            wrap_width: Some(400.0),
            ..params()
        };
        let left = layout(BUNDLED_INTER, "ab", base).unwrap();
        let right = layout(
            BUNDLED_INTER,
            "ab",
            TextParams {
                align: TextAlign::Right,
                ..base
            },
        )
        .unwrap();
        let centre = layout(
            BUNDLED_INTER,
            "ab",
            TextParams {
                align: TextAlign::Center,
                ..base
            },
        )
        .unwrap();
        let x = |l: &Layout| l.lines[0].glyphs[0].x;
        assert_eq!(x(&left), 0.0);
        assert!((x(&right) - 2.0 * x(&centre)).abs() < 0.01);
        let j = layout(
            BUNDLED_INTER,
            "word word word word word word",
            TextParams {
                align: TextAlign::Justify,
                wrap_width: Some(300.0),
                ..params()
            },
        )
        .unwrap();
        let first = &j.lines[0];
        let last_g = first.glyphs.last().unwrap();
        assert!(
            last_g.x > 200.0,
            "justified first line reaches the right side"
        );
    }

    #[test]
    fn letter_spacing_widens() {
        let a = layout(BUNDLED_INTER, "spacing", params()).unwrap().width;
        let b = layout(
            BUNDLED_INTER,
            "spacing",
            TextParams {
                letter_spacing: 0.2,
                ..params()
            },
        )
        .unwrap()
        .width;
        assert!((b - a - 7.0 * 0.2 * 40.0).abs() < 0.5, "{a} {b}");
    }
}
