//! Path operations applied before stroking: trim paths, dashes and line-end decorations
//! (spec 05 §6.2). Everything works per contour, so a shape made of several contours trims and
//! dashes each one the same way.

use lyon::algorithms::measure::{PathMeasurements, SampleType};
use lyon::math::{vector, Point, Vector};
use lyon::path::{Event, Path, Winding};
use mz_model::paint::LineEnd;

/// Flattening tolerance used for length measurement (path units).
const MEASURE_TOLERANCE: f32 = 0.05;
/// Upper bound on dashes per contour, so a tiny pattern on a long path cannot stall a frame.
const MAX_DASHES: usize = 20_000;
/// Length used for zero-length dashes so the stroker draws their caps.
const DOT: f32 = 0.01;

/// One contour of a path and whether it is closed.
struct Contour {
    path: Path,
    closed: bool,
}

fn contours(path: &Path) -> Vec<Contour> {
    let mut out = Vec::new();
    let mut b = Path::builder();
    let mut open = false;
    for ev in path.iter() {
        match ev {
            Event::Begin { at } => {
                b.begin(at);
                open = true;
            }
            Event::Line { to, .. } => {
                b.line_to(to);
            }
            Event::Quadratic { ctrl, to, .. } => {
                b.quadratic_bezier_to(ctrl, to);
            }
            Event::Cubic {
                ctrl1, ctrl2, to, ..
            } => {
                b.cubic_bezier_to(ctrl1, ctrl2, to);
            }
            Event::End { close, .. } => {
                if open {
                    b.end(close);
                    let done = std::mem::replace(&mut b, Path::builder());
                    out.push(Contour {
                        path: done.build(),
                        closed: close,
                    });
                    open = false;
                }
            }
        }
    }
    out
}

/// The path's contours as separate paths, in order.
pub fn split_contours(path: &Path) -> Vec<Path> {
    contours(path).into_iter().map(|c| c.path).collect()
}

/// Appends the part of `c` between distances `from..to` (`to` may exceed the length on closed
/// contours, wrapping around the start).
fn append_range(
    c: &Contour,
    m: &PathMeasurements,
    from: f32,
    to: f32,
    out: &mut lyon::path::path::BuilderWithAttributes,
) {
    let len = m.length();
    let mut sampler = m.create_sampler(&c.path, SampleType::Distance);
    if c.closed && to > len {
        sampler.split_range(from..len, out);
        sampler.split_range(0.0..(to - len).min(from), out);
    } else {
        sampler.split_range(from..to.min(len), out);
    }
}

/// Keeps the `start..end` fraction of each contour's length. `offset` shifts both ends; on closed
/// contours the kept part wraps around the start, on open ones it is clamped to the ends.
pub fn trim(path: &Path, start: f32, end: f32, offset: f32) -> Path {
    let (mut s, mut e) = (start.min(end), start.max(end));
    if e - s >= 1.0 && offset == 0.0 {
        return path.clone();
    }
    s += offset;
    e += offset;
    let mut out = Path::builder_with_attributes(0);
    for c in contours(path) {
        let m = PathMeasurements::from_path(&c.path, MEASURE_TOLERANCE);
        let len = m.length();
        if len <= 0.0 {
            continue;
        }
        if c.closed {
            if e - s >= 1.0 {
                append_range(&c, &m, 0.0, len, &mut out);
                continue;
            }
            let from = s.rem_euclid(1.0) * len;
            append_range(&c, &m, from, from + (e - s) * len, &mut out);
        } else {
            let (from, to) = (s.clamp(0.0, 1.0) * len, e.clamp(0.0, 1.0) * len);
            if to > from {
                append_range(&c, &m, from, to, &mut out);
            }
        }
    }
    out.build()
}

/// Splits each contour into dashes. `pattern` alternates dash and gap lengths (an odd-length
/// pattern repeats twice, as in SVG); `offset` shifts the pattern along the path.
pub fn dash(path: &Path, pattern: &[f32], offset: f32) -> Path {
    let mut pat: Vec<f32> = pattern.iter().map(|v| v.max(0.0)).collect();
    if pat.len() % 2 == 1 {
        pat.extend_from_within(..);
    }
    let cycle: f32 = pat.iter().sum();
    if pat.is_empty() || cycle <= 1e-3 {
        return path.clone();
    }
    let mut out = Path::builder_with_attributes(0);
    for c in contours(path) {
        let m = PathMeasurements::from_path(&c.path, MEASURE_TOLERANCE);
        let len = m.length();
        if len <= 0.0 {
            continue;
        }
        // Find where in the pattern distance 0 falls.
        let mut phase = offset.rem_euclid(cycle);
        let mut i = 0;
        while phase > 0.0 && phase >= pat[i] {
            phase -= pat[i];
            i = (i + 1) % pat.len();
        }
        let mut d = -phase;
        let mut sampler = m.create_sampler(&c.path, SampleType::Distance);
        let mut count = 0;
        while d < len && count < MAX_DASHES {
            let next = d + pat[i];
            if i % 2 == 0 && pat[i] > 0.0 && next > 0.0 {
                sampler.split_range(d.max(0.0)..next.min(len), &mut out);
                count += 1;
            } else if i % 2 == 0 && pat[i] == 0.0 && d >= 0.0 {
                // A zero-length dash is a dot: round or square caps draw it, butt caps hide it.
                let from = d.min(len - DOT).max(0.0);
                sampler.split_range(from..(from + DOT).min(len), &mut out);
                count += 1;
            }
            d = next;
            i = (i + 1) % pat.len();
        }
    }
    out.build()
}

/// Line-end decorations for every open contour: shapes to fill and shapes to stroke with the
/// line's own stroke style.
#[derive(Default)]
pub struct Ends {
    pub fill: Path,
    pub stroke: Path,
}

/// The point `fraction` (0..1) of the way along a path, measured over all its contours in
/// order, and the unit tangent there. Closed paths wrap around; open ones stop at their ends.
pub fn point_along(path: &Path, fraction: f32) -> Option<([f32; 2], [f32; 2])> {
    let parts: Vec<(Contour, PathMeasurements)> = contours(path)
        .into_iter()
        .map(|c| {
            let m = PathMeasurements::from_path(&c.path, MEASURE_TOLERANCE);
            (c, m)
        })
        .filter(|(_, m)| m.length() > 0.0)
        .collect();
    let total: f32 = parts.iter().map(|(_, m)| m.length()).sum();
    if total <= 0.0 {
        return None;
    }
    let closed = parts.iter().all(|(c, _)| c.closed);
    let f = if closed {
        fraction.rem_euclid(1.0)
    } else {
        fraction.clamp(0.0, 1.0)
    };
    let mut d = f * total;
    for (i, (c, m)) in parts.iter().enumerate() {
        let len = m.length();
        if d <= len || i == parts.len() - 1 {
            let mut sampler = m.create_sampler(&c.path, SampleType::Distance);
            let s = sampler.sample(d.min(len));
            let (p, t) = (s.position(), s.tangent());
            return Some(([p.x, p.y], [t.x, t.y]));
        }
        d -= len;
    }
    None
}

/// Builds `start` and `end` decorations of `size` (path units) at the ends of open contours.
pub fn line_ends(path: &Path, start: LineEnd, end: LineEnd, size: f32) -> Ends {
    if (start == LineEnd::None && end == LineEnd::None) || size <= 0.0 {
        return Ends::default();
    }
    let mut fill = Path::builder();
    let mut stroke = Path::builder();
    for c in contours(path) {
        if c.closed {
            continue;
        }
        let m = PathMeasurements::from_path(&c.path, MEASURE_TOLERANCE);
        let len = m.length();
        if len <= 0.0 {
            continue;
        }
        let mut sampler = m.create_sampler(&c.path, SampleType::Distance);
        let s = sampler.sample(0.0);
        let (sp, st) = (s.position(), s.tangent());
        let e = sampler.sample(len);
        let (ep, et) = (e.position(), e.tangent());
        // Decorations point away from the line: backwards at the start, forwards at the end.
        add_end(&mut fill, &mut stroke, start, sp, -st, size);
        add_end(&mut fill, &mut stroke, end, ep, et, size);
    }
    Ends {
        fill: fill.build(),
        stroke: stroke.build(),
    }
}

fn add_end(
    fill: &mut lyon::path::path::Builder,
    stroke: &mut lyon::path::path::Builder,
    kind: LineEnd,
    at: Point,
    dir: Vector,
    size: f32,
) {
    let dir = if dir.square_length() > 0.0 {
        dir.normalize()
    } else {
        vector(1.0, 0.0)
    };
    let n = vector(-dir.y, dir.x);
    let h = size / 2.0;
    // Points in the decoration's frame: x along `dir`, y along the normal.
    let p = |x: f32, y: f32| at + dir * x + n * y;
    let polygon = |b: &mut lyon::path::path::Builder, pts: &[Point]| {
        b.begin(pts[0]);
        for q in &pts[1..] {
            b.line_to(*q);
        }
        b.end(true);
    };
    match kind {
        LineEnd::None => {}
        LineEnd::Arrow => {
            stroke.begin(p(-size, -h));
            stroke.line_to(p(0.0, 0.0));
            stroke.line_to(p(-size, h));
            stroke.end(false);
        }
        LineEnd::ArrowFilled => polygon(
            fill,
            &[p(size * 0.5, 0.0), p(-size * 0.5, -h), p(-size * 0.5, h)],
        ),
        LineEnd::Bar => {
            stroke.begin(p(0.0, -h));
            stroke.line_to(p(0.0, h));
            stroke.end(false);
        }
        LineEnd::Square | LineEnd::SquareFilled => {
            let pts = [p(-h, -h), p(h, -h), p(h, h), p(-h, h)];
            polygon(
                if kind == LineEnd::Square {
                    stroke
                } else {
                    fill
                },
                &pts,
            );
        }
        LineEnd::Diamond | LineEnd::DiamondFilled => {
            let pts = [p(h, 0.0), p(0.0, h), p(-h, 0.0), p(0.0, -h)];
            polygon(
                if kind == LineEnd::Diamond {
                    stroke
                } else {
                    fill
                },
                &pts,
            );
        }
        LineEnd::Circle | LineEnd::CircleFilled => {
            let b = if kind == LineEnd::Circle {
                stroke
            } else {
                fill
            };
            b.add_circle(at, h, Winding::Positive);
        }
    }
}

/// Total length of all contours (tests and diagnostics).
pub fn length(path: &Path) -> f32 {
    contours(path)
        .iter()
        .map(|c| PathMeasurements::from_path(&c.path, MEASURE_TOLERANCE).length())
        .sum()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn points_along_a_square() {
        let mut b = Path::builder();
        b.begin(lyon::math::point(0.0, 0.0));
        b.line_to(lyon::math::point(100.0, 0.0));
        b.line_to(lyon::math::point(100.0, 100.0));
        b.line_to(lyon::math::point(0.0, 100.0));
        b.close();
        let sq = b.build();
        let (p, t) = point_along(&sq, 0.125).unwrap();
        assert!((p[0] - 50.0).abs() < 1e-3 && p[1].abs() < 1e-3, "{p:?}");
        assert!((t[0] - 1.0).abs() < 1e-3, "{t:?}");
        let (p, t) = point_along(&sq, 0.375).unwrap();
        assert!((p[0] - 100.0).abs() < 1e-3 && (p[1] - 50.0).abs() < 1e-3);
        assert!((t[1] - 1.0).abs() < 1e-3);
        // Closed paths wrap.
        let (p, _) = point_along(&sq, 1.125).unwrap();
        assert!((p[0] - 50.0).abs() < 1e-3);
    }
    use lyon::math::{point, Box2D};

    fn line(len: f32) -> Path {
        let mut b = Path::builder();
        b.begin(point(0.0, 0.0));
        b.line_to(point(len, 0.0));
        b.end(false);
        b.build()
    }

    fn square(side: f32) -> Path {
        let mut b = Path::builder();
        b.add_rectangle(
            &Box2D::new(point(0.0, 0.0), point(side, side)),
            Winding::Positive,
        );
        b.build()
    }

    fn close(a: f32, b: f32) -> bool {
        (a - b).abs() < 0.05
    }

    #[test]
    fn trims_open_and_closed_contours() {
        assert!(close(length(&trim(&line(100.0), 0.25, 0.75, 0.0)), 50.0));
        // Open: an offset pushes the range off the end, which clamps.
        assert!(close(length(&trim(&line(100.0), 0.5, 1.0, 0.25)), 25.0));
        // Closed: the same offset wraps around the start instead.
        assert!(close(length(&trim(&square(25.0), 0.5, 1.0, 0.25)), 50.0));
        assert!(close(length(&trim(&square(25.0), 0.0, 1.0, 0.0)), 100.0));
        assert_eq!(length(&trim(&line(100.0), 0.4, 0.4, 0.0)), 0.0);
        // Reversed ends behave like the sorted range.
        assert!(close(length(&trim(&line(100.0), 0.75, 0.25, 0.0)), 50.0));
    }

    #[test]
    fn dashes_cover_the_pattern_fraction() {
        // 10 on, 10 off over 100 → five dashes, half the length.
        let d = dash(&line(100.0), &[10.0, 10.0], 0.0);
        assert!(close(length(&d), 50.0));
        assert_eq!(contours(&d).len(), 5);
        // Offset by 5: the first dash is cut in half and a sixth half dash appears at the end.
        let d = dash(&line(100.0), &[10.0, 10.0], 5.0);
        assert!(close(length(&d), 50.0));
        assert_eq!(contours(&d).len(), 6);
        // An odd pattern repeats: [10] means 10 on, 10 off.
        assert!(close(length(&dash(&line(100.0), &[10.0], 0.0)), 50.0));
        // Degenerate patterns leave the path solid.
        assert!(close(length(&dash(&line(100.0), &[0.0, 0.0], 0.0)), 100.0));
    }

    #[test]
    fn zero_length_dashes_become_dots() {
        // [0, 10] over 100: dots at 0, 10, …, 90 (the pattern is half-open at the end).
        let d = dash(&line(100.0), &[0.0, 10.0], 0.0);
        assert_eq!(contours(&d).len(), 10);
        assert!(length(&d) < 0.2);
    }

    #[test]
    fn dash_count_is_bounded() {
        let d = dash(&line(1.0e6), &[0.01, 0.01], 0.0);
        assert!(contours(&d).len() <= MAX_DASHES);
    }

    #[test]
    fn line_ends_sit_on_open_contours_only() {
        let e = line_ends(&line(100.0), LineEnd::ArrowFilled, LineEnd::Circle, 10.0);
        assert_eq!(contours(&e.fill).len(), 1);
        assert_eq!(contours(&e.stroke).len(), 1);
        // The filled arrow at the start points backwards (towards negative x).
        let xs: Vec<f32> = e
            .fill
            .iter()
            .filter_map(|ev| match ev {
                Event::Begin { at } => Some(at.x),
                Event::Line { to, .. } => Some(to.x),
                _ => None,
            })
            .collect();
        assert!(xs.iter().any(|x| close(*x, -5.0)));
        let none = line_ends(&square(10.0), LineEnd::Arrow, LineEnd::Arrow, 10.0);
        assert!(contours(&none.fill).is_empty() && contours(&none.stroke).is_empty());
    }
}
