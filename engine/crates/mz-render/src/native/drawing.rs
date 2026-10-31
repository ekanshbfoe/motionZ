//! Gold's drawing effects: Drawing Progress, Stroke Color and Stroke Taper. Gold gives them their
//! own effect type (`VisualEffectParserKt.readEffect`) and the element renderers read them
//! directly instead of running a shader.

use mz_model::content::{BrushTool, Content, DrawingContent};
use mz_model::paint::Trim;
use mz_model::{Color, Element, EvalCtx, Track};

use super::{find, values, Params};

pub(crate) const DRAWING_PROGRESS: &str = "com.alightcreative.effects.drawing.progress";
pub(crate) const STROKE_COLOR: &str = "com.alightcreative.effects.drawing.strokecolor";
pub(crate) const STROKE_TAPER: &str = "com.alightcreative.effects.drawing.stroketaper";

/// Drawing Progress's Start and End as 0..1 fractions (Gold's settings are 0..100).
fn progress(el: &Element, ctx: EvalCtx) -> Option<(f32, f32)> {
    let inst = find(el, DRAWING_PROGRESS)?;
    let v = values(inst, ctx);
    let p = Params(&v);
    Some((
        (p.f("start", 0.0) / 100.0).clamp(0.0, 1.0),
        (p.f("end", 100.0) / 100.0).clamp(0.0, 1.0),
    ))
}

/// Drawing Progress trims the layer's outline; Stroke Color overrides its stroke (and a
/// drawing's pen strokes). True when anything changed.
pub(crate) fn strokes(el: &mut Element, ctx: EvalCtx) -> bool {
    let mut changed = false;
    if let (Some((a, b)), Some(st)) = (progress(el, ctx), el.decorations.stroke.as_mut()) {
        // Within any trim the stroke already has.
        let (s0, e0, off) = match &st.trim {
            Some(t) => (t.start.sample(ctx), t.end.sample(ctx), t.offset.sample(ctx)),
            None => (0.0, 1.0, 0.0),
        };
        st.trim = Some(Trim {
            start: Track::fixed(s0 + (e0 - s0) * a),
            end: Track::fixed(s0 + (e0 - s0) * b),
            offset: Track::fixed(off),
        });
        changed = true;
    }
    if let Some(inst) = find(el, STROKE_COLOR) {
        let v = values(inst, ctx);
        let c = Params(&v).rgba("color", [0.176, 0.118, 0.965, 1.0]);
        if let Some(st) = el.decorations.stroke.as_mut() {
            let a = st.color.sample(ctx).a;
            st.color = Track::fixed(Color::rgba(c[0], c[1], c[2], a));
            changed = true;
        }
        if let Content::Drawing(d) = &mut el.content {
            for s in d.strokes.iter_mut().filter(|s| s.tool != BrushTool::Eraser) {
                s.color = Color::rgba(c[0], c[1], c[2], s.color.a);
            }
            changed = true;
        }
    }
    changed
}

/// How a freehand drawing's strokes are cut and tapered this frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct DrawingFx {
    /// The part of the whole drawing shown, strokes in drawing order.
    pub(crate) start: f32,
    pub(crate) end: f32,
    /// Stroke Taper: width at the start and end of each stroke, and Squeeze (0..100).
    pub(crate) taper: Option<[f32; 3]>,
}

impl DrawingFx {
    pub(crate) fn of(el: &Element, ctx: EvalCtx) -> Option<DrawingFx> {
        if !matches!(el.content, Content::Drawing(_)) {
            return None;
        }
        let range = progress(el, ctx);
        let taper = find(el, STROKE_TAPER).map(|inst| {
            let v = values(inst, ctx);
            let p = Params(&v);
            [p.f("start", 0.0), p.f("end", 1.0), p.f("squeeze", 0.0)]
        });
        if range.is_none() && taper.is_none() {
            return None;
        }
        let (start, end) = range.unwrap_or((0.0, 1.0));
        Some(DrawingFx { start, end, taper })
    }

    /// Each stroke's shown part (0..1 of its own length): the drawing's range laid over the
    /// strokes end to end by their lengths.
    pub(crate) fn ranges(&self, d: &DrawingContent) -> Vec<(f32, f32)> {
        let lens: Vec<f32> = d
            .strokes
            .iter()
            .map(|s| {
                s.points
                    .windows(2)
                    .map(|w| (w[1].x - w[0].x).hypot(w[1].y - w[0].y))
                    .sum::<f32>()
                    .max(1e-3)
            })
            .collect();
        let total: f32 = lens.iter().sum();
        let (a, b) = (
            self.start.min(self.end) * total,
            self.start.max(self.end) * total,
        );
        let mut at = 0.0;
        lens.iter()
            .map(|&l| {
                let r = (
                    ((a - at) / l).clamp(0.0, 1.0),
                    ((b - at) / l).clamp(0.0, 1.0),
                );
                at += l;
                r
            })
            .collect()
    }

    /// The width multiplier at `u` (0..1 along a stroke).
    pub(crate) fn width(&self, u: f32) -> f32 {
        let Some([s, e, squeeze]) = self.taper else {
            return 1.0;
        };
        let w = s + (e - s) * u;
        let pinch = (4.0 * u * (1.0 - u))
            .max(0.0)
            .powf(squeeze.max(0.0) / 100.0);
        w * pinch
    }

    /// Identifies these settings for the mesh cache.
    pub(crate) fn key(&self) -> [u32; 5] {
        let [s, e, q] = self.taper.unwrap_or([1.0, 1.0, 0.0]);
        [
            self.start.to_bits(),
            self.end.to_bits(),
            s.to_bits(),
            e.to_bits(),
            q.to_bits(),
        ]
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::content::{BrushPoint, BrushStroke};

    fn line(len: f32) -> BrushStroke {
        BrushStroke {
            tool: BrushTool::Pen,
            color: Color::WHITE,
            width: 4.0,
            points: vec![
                BrushPoint {
                    x: 0.0,
                    y: 0.0,
                    pressure: 1.0,
                },
                BrushPoint {
                    x: len,
                    y: 0.0,
                    pressure: 1.0,
                },
            ],
        }
    }

    #[test]
    fn progress_runs_through_the_strokes_in_order() {
        let d = DrawingContent {
            strokes: vec![line(100.0), line(300.0)],
        };
        let fx = DrawingFx {
            start: 0.0,
            end: 0.5,
            taper: None,
        };
        let r = fx.ranges(&d);
        assert_eq!(r[0], (0.0, 1.0));
        assert!((r[1].1 - 1.0 / 3.0).abs() < 1e-4, "{r:?}");
    }

    #[test]
    fn taper_runs_from_start_to_end_width() {
        let fx = DrawingFx {
            start: 0.0,
            end: 1.0,
            taper: Some([0.0, 1.0, 0.0]),
        };
        assert_eq!(fx.width(0.0), 0.0);
        assert_eq!(fx.width(1.0), 1.0);
        let pinched = DrawingFx {
            taper: Some([1.0, 1.0, 100.0]),
            ..fx
        };
        assert_eq!(pinched.width(0.5), 1.0);
        assert!(pinched.width(0.05) < 0.3);
    }
}
