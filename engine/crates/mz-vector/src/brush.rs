//! Freehand strokes (spec 05 §6.11): pressure points smoothed with Catmull-Rom curves and turned
//! into one fillable outline. Every stroke is a union of round stamps and the tangent hulls
//! between them, filled with the non-zero rule, so a translucent stroke never darkens where it
//! overlaps itself and variable width stays smooth.

use lyon::math::{point, vector, Point};
use lyon::path::{Path, Winding};
use mz_model::content::{BrushPoint, BrushStroke, BrushTool};

/// Smallest width a pressure-sensitive brush reaches, as a fraction of its full width.
const MIN_PRESSURE_WIDTH: f32 = 0.15;
/// Most points a stroke is subdivided into (bounds work on very long strokes).
const MAX_SAMPLES: usize = 20_000;

/// A point on the smoothed stroke with its radius.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Stamp {
    pub at: Point,
    pub radius: f32,
}

/// Stroke radius at a pressure for a tool.
fn radius(tool: BrushTool, width: f32, pressure: f32) -> f32 {
    let w = match tool {
        BrushTool::Brush => {
            width * (MIN_PRESSURE_WIDTH + (1.0 - MIN_PRESSURE_WIDTH) * pressure.clamp(0.0, 1.0))
        }
        BrushTool::Pen | BrushTool::Marker | BrushTool::Eraser => width,
    };
    (w / 2.0).max(0.05)
}

fn catmull_rom(p0: f32, p1: f32, p2: f32, p3: f32, t: f32) -> f32 {
    let t2 = t * t;
    let t3 = t2 * t;
    0.5 * ((2.0 * p1)
        + (-p0 + p2) * t
        + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
}

/// The smoothed stroke as stamps spaced at most `step` apart (path units).
pub fn stamps(stroke: &BrushStroke, step: f32) -> Vec<Stamp> {
    let pts = &stroke.points;
    let step = step.max(0.05);
    let at = |p: &BrushPoint| Stamp {
        at: point(p.x, p.y),
        radius: radius(stroke.tool, stroke.width, p.pressure),
    };
    if pts.len() < 2 {
        return pts.iter().map(at).collect();
    }
    let mut out = vec![at(&pts[0])];
    for i in 0..pts.len() - 1 {
        let (p0, p1, p2, p3) = (
            &pts[i.saturating_sub(1)],
            &pts[i],
            &pts[i + 1],
            &pts[(i + 2).min(pts.len() - 1)],
        );
        let len = ((p2.x - p1.x).powi(2) + (p2.y - p1.y).powi(2)).sqrt();
        let n = ((len / step).ceil() as usize).clamp(1, 256);
        for k in 1..=n {
            if out.len() >= MAX_SAMPLES {
                return out;
            }
            let t = k as f32 / n as f32;
            let x = catmull_rom(p0.x, p1.x, p2.x, p3.x, t);
            let y = catmull_rom(p0.y, p1.y, p2.y, p3.y, t);
            let pressure = p1.pressure + (p2.pressure - p1.pressure) * t;
            out.push(Stamp {
                at: point(x, y),
                radius: radius(stroke.tool, stroke.width, pressure),
            });
        }
    }
    out
}

/// The stroke's outline: a circle per stamp plus the hull between neighbouring stamps, all
/// wound the same way so a non-zero fill unions them.
pub fn brush_path(stroke: &BrushStroke, tolerance: f32) -> Path {
    brush_path_with(stroke, tolerance, (0.0, 1.0), &|_| 1.0)
}

/// [`brush_path`] keeping only the `range` fraction of the stroke's length, with each stamp's
/// width multiplied by `taper(u)` (`u` = 0..1 along the whole stroke).
pub fn brush_path_with(
    stroke: &BrushStroke,
    tolerance: f32,
    range: (f32, f32),
    taper: &dyn Fn(f32) -> f32,
) -> Path {
    // Stamps closer than the flattening tolerance would only add triangles.
    let step = (tolerance * 4.0).max(stroke.width * 0.2).max(0.25);
    let s = stamps(stroke, step);
    let mut along = Vec::with_capacity(s.len());
    let mut total = 0.0;
    for (i, st) in s.iter().enumerate() {
        if i > 0 {
            total += (st.at - s[i - 1].at).length();
        }
        along.push(total);
    }
    let (a, b) = (range.0.min(range.1), range.0.max(range.1));
    let s: Vec<Stamp> = s
        .iter()
        .zip(&along)
        .filter_map(|(st, d)| {
            let u = if total > 0.0 { d / total } else { 0.0 };
            (u >= a - 1e-6 && u <= b + 1e-6).then(|| Stamp {
                at: st.at,
                radius: (st.radius * taper(u).max(0.0)).max(0.05),
            })
        })
        .collect();
    let mut b = Path::builder();
    for st in &s {
        b.add_circle(st.at, st.radius, Winding::Positive);
    }
    for w in s.windows(2) {
        if let Some(quad) = hull(w[0], w[1]) {
            b.begin(quad[0]);
            for q in &quad[1..] {
                b.line_to(*q);
            }
            b.end(true);
        }
    }
    b.build()
}

/// The quadrilateral between the outer tangents of two stamps, wound like `add_circle`'s
/// positive winding, or `None` when one stamp contains the other.
fn hull(a: Stamp, b: Stamp) -> Option<[Point; 4]> {
    let d = b.at - a.at;
    let len = d.length();
    if len <= (a.radius - b.radius).abs() + 1e-4 {
        return None;
    }
    let u = d / len;
    let n = vector(-u.y, u.x);
    let sin = (a.radius - b.radius) / len;
    let cos = (1.0 - sin * sin).max(0.0).sqrt();
    let w1 = u * sin + n * cos;
    let w2 = u * sin - n * cos;
    let quad = [
        a.at + w1 * a.radius,
        b.at + w1 * b.radius,
        b.at + w2 * b.radius,
        a.at + w2 * a.radius,
    ];
    // Match the circles' orientation (positive area in y-down coordinates).
    let area: f32 = (0..4)
        .map(|i| {
            let (p, q) = (quad[i], quad[(i + 1) % 4]);
            p.x * q.y - q.x * p.y
        })
        .sum();
    Some(if area >= 0.0 {
        quad
    } else {
        [quad[3], quad[2], quad[1], quad[0]]
    })
}

/// `[min_x, min_y, max_x, max_y]` of all strokes, padded by their widths.
pub fn strokes_bounds(strokes: &[BrushStroke]) -> Option<[f32; 4]> {
    let mut out: Option<[f32; 4]> = None;
    for s in strokes {
        let r = s.width; // a full width covers any pressure plus smoothing overshoot
        for p in &s.points {
            let b = [p.x - r, p.y - r, p.x + r, p.y + r];
            out = Some(match out {
                None => b,
                Some(o) => [
                    o[0].min(b[0]),
                    o[1].min(b[1]),
                    o[2].max(b[2]),
                    o[3].max(b[3]),
                ],
            });
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::tess::fill;
    use mz_model::Color;

    fn stroke(tool: BrushTool, pts: &[(f32, f32, f32)]) -> BrushStroke {
        BrushStroke {
            tool,
            color: Color::WHITE,
            width: 10.0,
            points: pts
                .iter()
                .map(|&(x, y, pressure)| BrushPoint { x, y, pressure })
                .collect(),
        }
    }

    #[test]
    fn straight_pen_line_is_a_capsule() {
        let s = stroke(BrushTool::Pen, &[(0.0, 0.0, 1.0), (100.0, 0.0, 1.0)]);
        let mesh = fill(&brush_path(&s, 0.05), false, 0.05);
        // Rectangle 100×10 plus a full circle of radius 5 from the two caps.
        let expected = 100.0 * 10.0 + std::f32::consts::PI * 25.0;
        assert!(
            (mesh.area() - expected).abs() / expected < 0.03,
            "{}",
            mesh.area()
        );
    }

    #[test]
    fn overlaps_union_instead_of_stacking() {
        // A stroke that doubles back over itself covers no more than the single pass.
        let once = stroke(BrushTool::Marker, &[(0.0, 0.0, 1.0), (100.0, 0.0, 1.0)]);
        let back = stroke(
            BrushTool::Marker,
            &[(0.0, 0.0, 1.0), (100.0, 0.0, 1.0), (0.0, 0.0, 1.0)],
        );
        let a = fill(&brush_path(&once, 0.05), false, 0.05).area();
        let b = fill(&brush_path(&back, 0.05), false, 0.05).area();
        // Tessellated triangles can overlap only if the union failed; the areas match.
        assert!((a - b).abs() / a < 0.05, "{a} vs {b}");
    }

    #[test]
    fn brush_width_follows_pressure() {
        let s = stroke(BrushTool::Brush, &[(0.0, 0.0, 0.0), (100.0, 0.0, 1.0)]);
        let st = stamps(&s, 1.0);
        assert!((st[0].radius - 0.75).abs() < 1e-3);
        assert!((st.last().unwrap().radius - 5.0).abs() < 1e-3);
        let pen = stroke(BrushTool::Pen, &[(0.0, 0.0, 0.0), (100.0, 0.0, 1.0)]);
        assert!(stamps(&pen, 1.0)
            .iter()
            .all(|s| (s.radius - 5.0).abs() < 1e-3));
    }

    #[test]
    fn smoothing_passes_through_the_input_points() {
        let s = stroke(
            BrushTool::Pen,
            &[(0.0, 0.0, 1.0), (50.0, 40.0, 1.0), (100.0, 0.0, 1.0)],
        );
        let st = stamps(&s, 2.0);
        assert!(st
            .iter()
            .any(|p| (p.at - point(50.0, 40.0)).length() < 1e-3));
        assert!(st.len() > 40);
        let b = strokes_bounds(&[s]).unwrap();
        assert_eq!(b, [-10.0, -10.0, 110.0, 50.0]);
    }

    #[test]
    fn single_point_is_a_dot() {
        let s = stroke(BrushTool::Pen, &[(5.0, 5.0, 1.0)]);
        let mesh = fill(&brush_path(&s, 0.05), false, 0.05);
        assert!((mesh.area() - std::f32::consts::PI * 25.0).abs() < 2.0);
    }
}
