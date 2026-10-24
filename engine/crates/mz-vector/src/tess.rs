use lyon::path::Path;
use lyon::tessellation::{
    BuffersBuilder, FillOptions, FillRule, FillTessellator, FillVertex, LineCap as LCap,
    LineJoin as LJoin, StrokeOptions, StrokeTessellator, StrokeVertex, VertexBuffers,
};
use mz_model::paint::{LineCap, LineJoin};

/// Triangles in local coordinates: `positions` are x, y pairs.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Mesh {
    pub positions: Vec<f32>,
    pub indices: Vec<u32>,
}

impl Mesh {
    pub fn is_empty(&self) -> bool {
        self.indices.is_empty()
    }

    pub fn triangle_count(&self) -> usize {
        self.indices.len() / 3
    }

    /// Signed area sum of all triangles (useful in tests).
    pub fn area(&self) -> f32 {
        self.indices
            .chunks_exact(3)
            .map(|t| {
                let p = |i: u32| {
                    (
                        self.positions[i as usize * 2],
                        self.positions[i as usize * 2 + 1],
                    )
                };
                let (a, b, c) = (p(t[0]), p(t[1]), p(t[2]));
                ((b.0 - a.0) * (c.1 - a.1) - (c.0 - a.0) * (b.1 - a.1)).abs() / 2.0
            })
            .sum()
    }

    /// `[min_x, min_y, max_x, max_y]` of the vertices, or `None` when empty.
    pub fn bounds(&self) -> Option<[f32; 4]> {
        let mut it = self.positions.chunks_exact(2);
        let first = it.next()?;
        let mut b = [first[0], first[1], first[0], first[1]];
        for p in it {
            b[0] = b[0].min(p[0]);
            b[1] = b[1].min(p[1]);
            b[2] = b[2].max(p[0]);
            b[3] = b[3].max(p[1]);
        }
        Some(b)
    }

    /// A `w`×`h` rectangle centred on the origin.
    pub fn rect(w: f32, h: f32) -> Mesh {
        let (x, y) = (w / 2.0, h / 2.0);
        Mesh {
            positions: vec![-x, -y, x, -y, x, y, -x, y],
            indices: vec![0, 1, 2, 0, 2, 3],
        }
    }

    fn from(b: VertexBuffers<[f32; 2], u32>) -> Mesh {
        Mesh {
            positions: b.vertices.into_iter().flatten().collect(),
            indices: b.indices,
        }
    }
}

/// `[min_x, min_y, max_x, max_y]` of a path's control polygon (contains the curve), or `None`
/// when the path is empty.
pub fn path_bounds(path: &Path) -> Option<[f32; 4]> {
    let mut b: Option<[f32; 4]> = None;
    for p in path.iter().flat_map(|ev| {
        use lyon::path::Event;
        match ev {
            Event::Begin { at } => vec![at],
            Event::Line { to, .. } => vec![to],
            Event::Quadratic { ctrl, to, .. } => vec![ctrl, to],
            Event::Cubic {
                ctrl1, ctrl2, to, ..
            } => vec![ctrl1, ctrl2, to],
            Event::End { .. } => vec![],
        }
    }) {
        b = Some(match b {
            None => [p.x, p.y, p.x, p.y],
            Some(b) => [b[0].min(p.x), b[1].min(p.y), b[2].max(p.x), b[3].max(p.y)],
        });
    }
    b
}

/// Fills `path` (non-zero winding, so overlapping contours merge; holes come from even-odd).
pub fn fill(path: &Path, even_odd: bool, tolerance: f32) -> Mesh {
    let mut buffers: VertexBuffers<[f32; 2], u32> = VertexBuffers::new();
    let opts = FillOptions::tolerance(tolerance.max(0.01)).with_fill_rule(if even_odd {
        FillRule::EvenOdd
    } else {
        FillRule::NonZero
    });
    let res = FillTessellator::new().tessellate_path(
        path,
        &opts,
        &mut BuffersBuilder::new(&mut buffers, |v: FillVertex| v.position().to_array()),
    );
    if res.is_err() {
        return Mesh::default();
    }
    Mesh::from(buffers)
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct StrokeStyle {
    pub width: f32,
    pub cap: LineCap,
    pub join: LineJoin,
    pub miter_limit: f32,
}

pub fn stroke(path: &Path, style: StrokeStyle, tolerance: f32) -> Mesh {
    if style.width <= 0.0 {
        return Mesh::default();
    }
    let cap = match style.cap {
        LineCap::Butt => LCap::Butt,
        LineCap::Round => LCap::Round,
        LineCap::Square => LCap::Square,
    };
    let join = match style.join {
        LineJoin::Miter => LJoin::Miter,
        LineJoin::Round => LJoin::Round,
        LineJoin::Bevel => LJoin::Bevel,
    };
    let opts = StrokeOptions::tolerance(tolerance.max(0.01))
        .with_line_width(style.width)
        .with_line_cap(cap)
        .with_line_join(join)
        .with_miter_limit(style.miter_limit.max(1.0));
    let mut buffers: VertexBuffers<[f32; 2], u32> = VertexBuffers::new();
    let res = StrokeTessellator::new().tessellate_path(
        path,
        &opts,
        &mut BuffersBuilder::new(&mut buffers, |v: StrokeVertex| v.position().to_array()),
    );
    if res.is_err() {
        return Mesh::default();
    }
    Mesh::from(buffers)
}

#[cfg(test)]
mod tests {
    use super::*;
    use lyon::math::point;

    #[test]
    fn path_bounds_cover_curves() {
        let mut b = Path::builder();
        b.begin(point(0.0, 0.0));
        b.cubic_bezier_to(point(10.0, -5.0), point(20.0, 5.0), point(30.0, 0.0));
        b.end(false);
        assert_eq!(path_bounds(&b.build()), Some([0.0, -5.0, 30.0, 5.0]));
        assert_eq!(path_bounds(&Path::new()), None);
    }

    #[test]
    fn rect_bounds_and_area() {
        let r = Mesh::rect(40.0, 10.0);
        assert_eq!(r.bounds(), Some([-20.0, -5.0, 20.0, 5.0]));
        assert!((r.area() - 400.0).abs() < 1e-3);
        assert_eq!(Mesh::default().bounds(), None);
    }

    fn square(s: f32) -> Path {
        let mut b = Path::builder();
        b.begin(point(0.0, 0.0));
        b.line_to(point(s, 0.0));
        b.line_to(point(s, s));
        b.line_to(point(0.0, s));
        b.close();
        b.build()
    }

    #[test]
    fn fill_area_matches_geometry() {
        let m = fill(&square(10.0), false, 0.1);
        assert!((m.area() - 100.0).abs() < 1e-3);
        assert_eq!(m.triangle_count(), 2);
    }

    #[test]
    fn even_odd_cuts_holes() {
        let mut b = Path::builder();
        for (o, s) in [(0.0, 10.0), (3.0, 4.0)] {
            b.begin(point(o, o));
            b.line_to(point(o + s, o));
            b.line_to(point(o + s, o + s));
            b.line_to(point(o, o + s));
            b.close();
        }
        let p = b.build();
        assert!((fill(&p, true, 0.1).area() - 84.0).abs() < 1e-3);
        assert!((fill(&p, false, 0.1).area() - 100.0).abs() < 1e-3);
    }

    #[test]
    fn stroke_covers_the_outline() {
        let s = StrokeStyle {
            width: 2.0,
            cap: LineCap::Butt,
            join: LineJoin::Miter,
            miter_limit: 4.0,
        };
        let m = stroke(&square(10.0), s, 0.1);
        // Outer 12×12 minus inner 8×8.
        assert!((m.area() - 80.0).abs() < 0.5, "{}", m.area());
        assert!(stroke(&square(10.0), StrokeStyle { width: 0.0, ..s }, 0.1).is_empty());
    }
}
