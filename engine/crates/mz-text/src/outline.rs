//! Glyph outlines as vector paths: plain glyphs merge into one path filled with the text's fill,
//! colour (COLRv1) glyphs become layers that carry their own solid or gradient paint.

use std::collections::HashMap;

use lyon::math::{point, Point};
use lyon::path::Path;
use rustybuzz::ttf_parser::{self, colr, OutlineBuilder, RgbaColor};

use crate::fonts::{FaceId, FontStore};
use crate::layout::Layout;

/// Affine map `[a, b, c, d, e, f]`: (x, y) → (a·x + c·y + e, b·x + d·y + f).
type Affine = [f32; 6];

fn apply(m: &Affine, x: f32, y: f32) -> Point {
    point(m[0] * x + m[2] * y + m[4], m[1] * x + m[3] * y + m[5])
}

/// `outer ∘ inner`: applies `inner` first.
fn compose(outer: &Affine, inner: &Affine) -> Affine {
    [
        outer[0] * inner[0] + outer[2] * inner[1],
        outer[1] * inner[0] + outer[3] * inner[1],
        outer[0] * inner[2] + outer[2] * inner[3],
        outer[1] * inner[2] + outer[3] * inner[3],
        outer[0] * inner[4] + outer[2] * inner[5] + outer[4],
        outer[1] * inner[4] + outer[3] * inner[5] + outer[5],
    ]
}

struct Sink<'a> {
    b: &'a mut lyon::path::path::Builder,
    m: Affine,
    open: bool,
}

impl OutlineBuilder for Sink<'_> {
    fn move_to(&mut self, x: f32, y: f32) {
        if self.open {
            self.b.end(true);
        }
        self.b.begin(apply(&self.m, x, y));
        self.open = true;
    }
    fn line_to(&mut self, x: f32, y: f32) {
        self.b.line_to(apply(&self.m, x, y));
    }
    fn quad_to(&mut self, x1: f32, y1: f32, x: f32, y: f32) {
        self.b
            .quadratic_bezier_to(apply(&self.m, x1, y1), apply(&self.m, x, y));
    }
    fn curve_to(&mut self, x1: f32, y1: f32, x2: f32, y2: f32, x: f32, y: f32) {
        self.b.cubic_bezier_to(
            apply(&self.m, x1, y1),
            apply(&self.m, x2, y2),
            apply(&self.m, x, y),
        );
    }
    fn close(&mut self) {
        if self.open {
            self.b.end(true);
            self.open = false;
        }
    }
}

fn outline(face: &ttf_parser::Face<'_>, id: u16, m: Affine, b: &mut lyon::path::path::Builder) {
    let mut sink = Sink { b, m, open: false };
    face.outline_glyph(ttf_parser::GlyphId(id), &mut sink);
    if sink.open {
        sink.b.end(true);
    }
}

/// Straight-alpha RGBA, 0..1.
pub type Rgba = [f32; 4];

/// Paint of one colour-glyph layer, in layout pixels.
#[derive(Clone, Debug, PartialEq)]
pub enum GlyphPaint {
    Solid(Rgba),
    /// From `start` to `end`.
    Linear {
        start: Point,
        end: Point,
        stops: Vec<(f32, Rgba)>,
    },
    /// Circles around `center` out to `radius`.
    Radial {
        center: Point,
        radius: f32,
        stops: Vec<(f32, Rgba)>,
    },
    /// Around `center`, starting in the direction of `toward`, clockwise on screen.
    Sweep {
        center: Point,
        toward: Point,
        stops: Vec<(f32, Rgba)>,
    },
}

#[derive(Clone, Debug)]
pub struct ColorLayer {
    pub path: Path,
    pub paint: GlyphPaint,
}

/// A text block's geometry: plain glyphs as one path, colour glyphs as painted layers (drawn
/// after the plain path, in order).
#[derive(Clone, Debug)]
pub struct TextGeometry {
    pub mono: Path,
    pub color: Vec<ColorLayer>,
}

fn rgba(c: RgbaColor) -> Rgba {
    [
        c.red as f32 / 255.0,
        c.green as f32 / 255.0,
        c.blue as f32 / 255.0,
        c.alpha as f32 / 255.0,
    ]
}

/// Collects COLRv1 painting into layers. Each paint fills the innermost glyph clip; clip boxes
/// and composite modes other than source-over are approximated (Noto emoji use neither in ways
/// that show).
struct Painter<'f, 'a> {
    face: &'a ttf_parser::Face<'f>,
    base: Affine,
    transforms: Vec<Affine>,
    current: Option<Path>,
    clips: Vec<Option<Path>>,
    out: &'a mut Vec<ColorLayer>,
}

impl Painter<'_, '_> {
    fn m(&self) -> Affine {
        let t = self
            .transforms
            .last()
            .copied()
            .unwrap_or([1.0, 0.0, 0.0, 1.0, 0.0, 0.0]);
        compose(&self.base, &t)
    }
}

impl<'a> colr::Painter<'a> for Painter<'a, '_> {
    fn outline_glyph(&mut self, glyph_id: ttf_parser::GlyphId) {
        let mut b = Path::builder();
        outline(self.face, glyph_id.0, self.m(), &mut b);
        self.current = Some(b.build());
    }

    fn paint(&mut self, paint: colr::Paint<'a>) {
        let Some(path) = self.clips.iter().rev().find_map(|c| c.clone()) else {
            return;
        };
        let m = self.m();
        let stops = |it: &mut dyn Iterator<Item = colr::ColorStop>| -> Vec<(f32, Rgba)> {
            let mut v: Vec<(f32, Rgba)> = it.map(|s| (s.stop_offset, rgba(s.color))).collect();
            v.sort_by(|a, b| a.0.total_cmp(&b.0));
            v
        };
        let paint = match paint {
            colr::Paint::Solid(c) => GlyphPaint::Solid(rgba(c)),
            colr::Paint::LinearGradient(g) => {
                // The colour line runs from p0 to p0 + the projection of p0→p1 onto the
                // normal of p0→p2 (COLRv1 spec).
                let (p0x, p0y) = (g.x0, g.y0);
                let (v1x, v1y) = (g.x1 - p0x, g.y1 - p0y);
                let (v2x, v2y) = (g.x2 - p0x, g.y2 - p0y);
                let (nx, ny) = (v2y, -v2x);
                let nn = nx * nx + ny * ny;
                let k = if nn > 0.0 {
                    (v1x * nx + v1y * ny) / nn
                } else {
                    0.0
                };
                let (ex, ey) = if nn > 0.0 {
                    (p0x + nx * k, p0y + ny * k)
                } else {
                    (g.x1, g.y1)
                };
                GlyphPaint::Linear {
                    start: apply(&m, p0x, p0y),
                    end: apply(&m, ex, ey),
                    stops: stops(&mut g.stops(0, &[])),
                }
            }
            colr::Paint::RadialGradient(g) => {
                // Two-circle gradients are drawn as one circle around the end centre; stops are
                // remapped so concentric gradients (the common case) are exact.
                let r1 = g.r1.max(1e-3);
                let center = apply(&m, g.x1, g.y1);
                let edge = apply(&m, g.x1 + r1, g.y1);
                let k0 = (g.r0 / r1).clamp(0.0, 1.0);
                let s = stops(&mut g.stops(0, &[]))
                    .into_iter()
                    .map(|(t, c)| (k0 + t * (1.0 - k0), c))
                    .collect();
                GlyphPaint::Radial {
                    center,
                    radius: (edge - center).length(),
                    stops: s,
                }
            }
            colr::Paint::SweepGradient(g) => {
                // Angles are in half turns, counter-clockwise in font space; the y flip to
                // screen space turns that clockwise.
                let a0 = g.start_angle * std::f32::consts::PI;
                let span = ((g.end_angle - g.start_angle) / 2.0).abs().max(1e-3);
                let center = apply(&m, g.center_x, g.center_y);
                let toward = apply(&m, g.center_x + a0.cos(), g.center_y + a0.sin());
                let s = stops(&mut g.stops(0, &[]))
                    .into_iter()
                    .map(|(t, c)| ((t * span).clamp(0.0, 1.0), c))
                    .collect();
                GlyphPaint::Sweep {
                    center,
                    toward,
                    stops: s,
                }
            }
        };
        self.out.push(ColorLayer { path, paint });
    }

    fn push_clip(&mut self) {
        self.clips.push(self.current.take());
    }

    fn push_clip_box(&mut self, _clipbox: colr::ClipBox) {
        self.clips.push(None);
    }

    fn pop_clip(&mut self) {
        self.clips.pop();
    }

    fn push_layer(&mut self, _mode: colr::CompositeMode) {}

    fn pop_layer(&mut self) {}

    fn push_transform(&mut self, t: ttf_parser::Transform) {
        let parent = self
            .transforms
            .last()
            .copied()
            .unwrap_or([1.0, 0.0, 0.0, 1.0, 0.0, 0.0]);
        self.transforms
            .push(compose(&parent, &[t.a, t.b, t.c, t.d, t.e, t.f]));
    }

    fn pop_transform(&mut self) {
        self.transforms.pop();
    }
}

fn foreground_color(foreground: Rgba) -> RgbaColor {
    RgbaColor::new(
        (foreground[0] * 255.0).round() as u8,
        (foreground[1] * 255.0).round() as u8,
        (foreground[2] * 255.0).round() as u8,
        (foreground[3] * 255.0).round() as u8,
    )
}

/// Visits every glyph with its parsed face (weight applied) and its font-unit → layout matrix.
fn each_glyph<'s>(
    store: &'s FontStore,
    l: &Layout,
    weight: u16,
    dx: f32,
    dy: f32,
    mut f: impl FnMut(&crate::layout::PositionedGlyph, &ttf_parser::Face<'s>, Affine),
) {
    let mut faces: HashMap<FaceId, Option<ttf_parser::Face<'s>>> = HashMap::new();
    for line in &l.lines {
        for g in &line.glyphs {
            let face = faces.entry(g.face).or_insert_with(|| {
                let fc = store.face(g.face);
                let mut face = ttf_parser::Face::parse(fc.data(), fc.index()).ok()?;
                if fc.is_variable_weight() {
                    face.set_variation(
                        ttf_parser::Tag::from_bytes(b"wght"),
                        weight.clamp(fc.weights.0, fc.weights.1) as f32,
                    );
                }
                Some(face)
            });
            let Some(face) = face.as_ref() else {
                continue;
            };
            f(g, face, [g.scale, 0.0, 0.0, -g.scale, g.x + dx, g.y + dy]);
        }
    }
}

/// One glyph's outline or colour layers into `mono` / `color`.
fn glyph_into(
    face: &ttf_parser::Face<'_>,
    id: u16,
    m: Affine,
    fg: RgbaColor,
    mono: &mut lyon::path::path::Builder,
    color: &mut Vec<ColorLayer>,
) {
    let gid = ttf_parser::GlyphId(id);
    if face.is_color_glyph(gid) {
        let mut p = Painter {
            face,
            base: m,
            transforms: Vec::new(),
            current: None,
            clips: Vec::new(),
            out: color,
        };
        if face.paint_color_glyph(gid, 0, fg, &mut p).is_some() {
            return;
        }
    }
    outline(face, id, m, mono);
}

/// The geometry of a laid-out text block, translated by (`dx`, `dy`). `weight` instances
/// variable fonts; `foreground` is the colour COLR glyphs use for "current colour" layers.
pub fn text_geometry(
    store: &FontStore,
    l: &Layout,
    weight: u16,
    foreground: Rgba,
    dx: f32,
    dy: f32,
) -> TextGeometry {
    let mut mono = Path::builder();
    let mut color = Vec::new();
    let fg = foreground_color(foreground);
    each_glyph(store, l, weight, dx, dy, |g, face, m| {
        glyph_into(face, g.id, m, fg, &mut mono, &mut color)
    });
    TextGeometry {
        mono: mono.build(),
        color,
    }
}

/// Like [`text_geometry`], one entry per glyph (for per-character animation), in layout order.
pub fn glyph_geometries(
    store: &FontStore,
    l: &Layout,
    weight: u16,
    foreground: Rgba,
    dx: f32,
    dy: f32,
) -> Vec<(crate::layout::PositionedGlyph, TextGeometry)> {
    let fg = foreground_color(foreground);
    let mut out = Vec::new();
    each_glyph(store, l, weight, dx, dy, |g, face, m| {
        let mut mono = Path::builder();
        let mut color = Vec::new();
        glyph_into(face, g.id, m, fg, &mut mono, &mut color);
        out.push((
            *g,
            TextGeometry {
                mono: mono.build(),
                color,
            },
        ));
    });
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::layout::{layout, TextParams};
    use mz_model::content::{FontRef, TextAlign};

    fn params() -> TextParams {
        TextParams {
            size: 50.0,
            weight: 400,
            align: TextAlign::Left,
            wrap_width: None,
            letter_spacing: 0.0,
            line_spacing: 1.2,
        }
    }

    #[test]
    fn outlines_sit_inside_the_layout_box() {
        let store = FontStore::with_bundled();
        let inter = store.resolve(&FontRef::default()).unwrap();
        let l = layout(&store, inter, "Hg", params());
        let g = text_geometry(&store, &l, 400, [1.0; 4], 0.0, 0.0);
        assert!(g.color.is_empty());
        let r = lyon::algorithms::aabb::bounding_box(g.mono.iter());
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

    #[test]
    fn emoji_become_colour_layers_with_gradients() {
        let store = FontStore::with_bundled();
        let inter = store.resolve(&FontRef::default()).unwrap();
        let l = layout(&store, inter, "A😀", params());
        let g = text_geometry(&store, &l, 400, [1.0; 4], 0.0, 0.0);
        // "A" is a plain outline; the grinning face paints several layers.
        assert!(!g.mono.iter().next().is_none());
        assert!(g.color.len() >= 3, "{}", g.color.len());
        assert!(g
            .color
            .iter()
            .any(|c| !matches!(c.paint, GlyphPaint::Solid(_))));
        // Layers sit to the right of the "A" and inside the em box.
        for c in &g.color {
            let r = lyon::algorithms::aabb::bounding_box(c.path.iter());
            assert!(r.min.x > 20.0 && r.max.x < l.width + 2.0, "{r:?}");
        }
    }
}
