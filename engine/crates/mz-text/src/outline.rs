use lyon::math::point;
use lyon::path::Path;
use rustybuzz::ttf_parser::{self, OutlineBuilder};

use crate::layout::Layout;

struct Sink<'a> {
    b: &'a mut lyon::path::path::Builder,
    ox: f32,
    oy: f32,
    s: f32,
    open: bool,
}

impl Sink<'_> {
    fn p(&self, x: f32, y: f32) -> lyon::math::Point {
        // Font units are y-up; layout space is y-down.
        point(self.ox + x * self.s, self.oy - y * self.s)
    }
}

impl OutlineBuilder for Sink<'_> {
    fn move_to(&mut self, x: f32, y: f32) {
        if self.open {
            self.b.end(true);
        }
        let q = self.p(x, y);
        self.b.begin(q);
        self.open = true;
    }
    fn line_to(&mut self, x: f32, y: f32) {
        let q = self.p(x, y);
        self.b.line_to(q);
    }
    fn quad_to(&mut self, x1: f32, y1: f32, x: f32, y: f32) {
        let (c, q) = (self.p(x1, y1), self.p(x, y));
        self.b.quadratic_bezier_to(c, q);
    }
    fn curve_to(&mut self, x1: f32, y1: f32, x2: f32, y2: f32, x: f32, y: f32) {
        let (c1, c2, q) = (self.p(x1, y1), self.p(x2, y2), self.p(x, y));
        self.b.cubic_bezier_to(c1, c2, q);
    }
    fn close(&mut self) {
        if self.open {
            self.b.end(true);
            self.open = false;
        }
    }
}

/// The outlines of a laid-out text block as one path, translated by (`dx`, `dy`).
pub fn text_path(font: &[u8], weight: u16, l: &Layout, dx: f32, dy: f32) -> Path {
    let mut b = Path::builder();
    let Ok(mut face) = ttf_parser::Face::parse(font, 0) else {
        return b.build();
    };
    face.set_variation(ttf_parser::Tag::from_bytes(b"wght"), weight as f32);
    for line in &l.lines {
        for g in &line.glyphs {
            let mut sink = Sink {
                b: &mut b,
                ox: g.x + dx,
                oy: g.y + dy,
                s: l.scale,
                open: false,
            };
            face.outline_glyph(ttf_parser::GlyphId(g.id), &mut sink);
            if sink.open {
                sink.b.end(true);
            }
        }
    }
    b.build()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::layout::{layout, TextParams};
    use crate::BUNDLED_INTER;
    use mz_model::content::TextAlign;

    #[test]
    fn outlines_sit_inside_the_layout_box() {
        let p = TextParams {
            size: 50.0,
            weight: 400,
            align: TextAlign::Left,
            wrap_width: None,
            letter_spacing: 0.0,
            line_spacing: 1.2,
        };
        let l = layout(BUNDLED_INTER, "Hg", p).unwrap();
        let path = text_path(BUNDLED_INTER, 400, &l, 0.0, 0.0);
        let r = lyon::algorithms::aabb::bounding_box(path.iter());
        assert!(
            r.min.x >= -1.0 && r.max.x <= l.width + 1.0,
            "{r:?} vs width {}",
            l.width
        );
        assert!(
            r.min.y >= -1.0 && r.max.y <= l.height + 1.0,
            "{r:?} vs height {}",
            l.height
        );
        assert!(
            r.max.y > l.lines[0].baseline,
            "the g descends below the baseline"
        );
    }
}
