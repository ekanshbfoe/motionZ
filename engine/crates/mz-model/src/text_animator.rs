//! Text animators (spec 05 §6.8): a range selector chooses which characters, words or lines are
//! affected and by how much; the animator's properties apply in proportion to that amount.

use serde::{Deserialize, Serialize};

use crate::math::{Color, Vec2};
use crate::track::{EvalCtx, Track};

/// What the selector counts.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum TextUnit {
    #[default]
    Characters,
    Words,
    Lines,
}

/// How the amount falls off across the selected range.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum SelectorShape {
    /// Full inside the range, none outside (partial at the edges).
    #[default]
    Square,
    /// Rising from start to end.
    RampUp,
    /// Falling from start to end.
    RampDown,
    /// Peaks in the middle of the range.
    Triangle,
    /// A half circle across the range.
    Round,
    /// An eased bump across the range.
    Smooth,
}

/// Chooses units by their position in the text, as fractions 0..1 of the unit count.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct RangeSelector {
    pub start: Track<f32>,
    pub end: Track<f32>,
    /// Shifts the whole range (animate this to sweep across the text).
    pub offset: Track<f32>,
    pub unit: TextUnit,
    pub shape: SelectorShape,
    /// Applies the amount to units in a shuffled order (seeded, so every render matches).
    pub randomize: bool,
    pub seed: u32,
    /// Scales the result (0..1; negative inverts).
    pub amount: Track<f32>,
}

impl Default for RangeSelector {
    fn default() -> Self {
        RangeSelector {
            start: Track::fixed(0.0),
            end: Track::fixed(1.0),
            offset: Track::fixed(0.0),
            unit: TextUnit::Characters,
            shape: SelectorShape::Square,
            randomize: false,
            seed: 1,
            amount: Track::fixed(1.0),
        }
    }
}

impl RangeSelector {
    /// How strongly unit `index` of `count` is selected at `ctx`, -1..1.
    pub fn amount_at(&self, index: usize, count: usize, ctx: EvalCtx) -> f32 {
        if count == 0 {
            return 0.0;
        }
        let pos = if self.randomize {
            shuffled(index, count, self.seed)
        } else {
            index
        };
        let off = self.offset.sample(ctx);
        let (mut a, mut b) = (self.start.sample(ctx) + off, self.end.sample(ctx) + off);
        if a > b {
            std::mem::swap(&mut a, &mut b);
        }
        let n = count as f32;
        // The unit occupies [pos/n, (pos+1)/n); square selection uses the overlap so a range
        // edge moving through a unit fades it in smoothly.
        let (u0, u1) = (pos as f32 / n, (pos + 1) as f32 / n);
        let width = b - a;
        let v = match self.shape {
            SelectorShape::Square => ((u1.min(b) - u0.max(a)) / (u1 - u0)).clamp(0.0, 1.0),
            _ if width <= 0.0 => 0.0,
            shape => {
                let t = (((u0 + u1) / 2.0) - a) / width;
                if !(0.0..=1.0).contains(&t) {
                    0.0
                } else {
                    match shape {
                        SelectorShape::RampUp => t,
                        SelectorShape::RampDown => 1.0 - t,
                        SelectorShape::Triangle => 1.0 - (2.0 * t - 1.0).abs(),
                        SelectorShape::Round => (1.0 - (2.0 * t - 1.0).powi(2)).max(0.0).sqrt(),
                        _ => {
                            let x = 1.0 - (2.0 * t - 1.0).abs();
                            x * x * (3.0 - 2.0 * x)
                        }
                    }
                }
            }
        };
        v * self.amount.sample(ctx)
    }
}

/// A seeded permutation of 0..count (Fisher-Yates with a small LCG), returning where `index`
/// lands.
fn shuffled(index: usize, count: usize, seed: u32) -> usize {
    let mut order: Vec<usize> = (0..count).collect();
    let mut s = seed.wrapping_mul(2654435761).wrapping_add(1) as u64;
    for i in (1..count).rev() {
        s = s
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407);
        let j = ((s >> 33) as usize) % (i + 1);
        order.swap(i, j);
    }
    order[index]
}

/// Property changes an animator applies at full selection.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct TextAnimatorProps {
    /// Offset in px.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub position: Option<Track<Vec2>>,
    /// Scale factor (1 = unchanged).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub scale: Option<Track<f32>>,
    /// Degrees.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rotation: Option<Track<f32>>,
    /// 0..1 (multiplies).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub opacity: Option<Track<f32>>,
    /// Replaces the fill colour.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub fill: Option<Track<Color>>,
    /// Extra spacing after each unit, in ems.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub tracking: Option<Track<f32>>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct TextAnimator {
    pub name: String,
    pub selector: RangeSelector,
    pub props: TextAnimatorProps,
}

/// The combined effect of all animators on one glyph.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct GlyphChange {
    pub offset: Vec2,
    pub scale: f32,
    pub rotation: f32,
    pub opacity: f32,
    /// Fill colour and how much of it replaces the original (0..1).
    pub fill: Option<(Color, f32)>,
    /// Extra advance in ems.
    pub tracking: f32,
}

impl Default for GlyphChange {
    fn default() -> Self {
        GlyphChange {
            offset: Vec2::ZERO,
            scale: 1.0,
            rotation: 0.0,
            opacity: 1.0,
            fill: None,
            tracking: 0.0,
        }
    }
}

/// Where a glyph sits among the text's units.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct UnitIndex {
    pub char: usize,
    pub chars: usize,
    pub word: usize,
    pub words: usize,
    pub line: usize,
    pub lines: usize,
}

/// Combines every animator for one glyph: offsets and rotations add, scales and opacities
/// multiply, fills mix in order.
pub fn glyph_change(animators: &[TextAnimator], at: UnitIndex, ctx: EvalCtx) -> GlyphChange {
    let mut g = GlyphChange::default();
    for a in animators {
        let (i, n) = match a.selector.unit {
            TextUnit::Characters => (at.char, at.chars),
            TextUnit::Words => (at.word, at.words),
            TextUnit::Lines => (at.line, at.lines),
        };
        let s = a.selector.amount_at(i, n, ctx);
        if s == 0.0 {
            continue;
        }
        let p = &a.props;
        if let Some(t) = &p.position {
            let v = t.sample(ctx);
            g.offset = Vec2::new(g.offset.x + v.x * s, g.offset.y + v.y * s);
        }
        if let Some(t) = &p.scale {
            g.scale *= 1.0 + (t.sample(ctx) - 1.0) * s;
        }
        if let Some(t) = &p.rotation {
            g.rotation += t.sample(ctx) * s;
        }
        if let Some(t) = &p.opacity {
            g.opacity *= 1.0 - (1.0 - t.sample(ctx).clamp(0.0, 1.0)) * s.clamp(0.0, 1.0);
        }
        if let Some(t) = &p.fill {
            g.fill = Some((t.sample(ctx), s.clamp(0.0, 1.0)));
        }
        if let Some(t) = &p.tracking {
            g.tracking += t.sample(ctx) * s;
        }
    }
    g
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ctx() -> EvalCtx {
        EvalCtx::new(0.0, 0.0)
    }

    #[test]
    fn square_selection_covers_the_range_with_soft_edges() {
        let s = RangeSelector {
            start: Track::fixed(0.0),
            end: Track::fixed(0.5),
            ..Default::default()
        };
        // Ten characters: 0..4 fully in, 5..9 out.
        assert_eq!(s.amount_at(0, 10, ctx()), 1.0);
        assert_eq!(s.amount_at(4, 10, ctx()), 1.0);
        assert_eq!(s.amount_at(5, 10, ctx()), 0.0);
        // A range ending halfway through a character selects half of it.
        let half = RangeSelector {
            end: Track::fixed(0.45),
            ..Default::default()
        };
        assert!((half.amount_at(4, 10, ctx()) - 0.5).abs() < 1e-5);
        // Offset slides the range.
        let slid = RangeSelector {
            end: Track::fixed(0.5),
            offset: Track::fixed(0.5),
            ..Default::default()
        };
        assert_eq!(slid.amount_at(0, 10, ctx()), 0.0);
        assert_eq!(slid.amount_at(9, 10, ctx()), 1.0);
    }

    #[test]
    fn shapes_and_randomisation() {
        let ramp = RangeSelector {
            shape: SelectorShape::RampUp,
            ..Default::default()
        };
        assert!(ramp.amount_at(0, 10, ctx()) < ramp.amount_at(9, 10, ctx()));
        let tri = RangeSelector {
            shape: SelectorShape::Triangle,
            ..Default::default()
        };
        assert!(tri.amount_at(5, 11, ctx()) > 0.99);
        assert!(tri.amount_at(0, 11, ctx()) < 0.1);
        // Randomised order is a permutation: every unit still gets exactly one slot.
        let mut seen: Vec<usize> = (0..20).map(|i| shuffled(i, 20, 7)).collect();
        seen.sort();
        assert_eq!(seen, (0..20).collect::<Vec<_>>());
        assert_ne!(
            (0..20).map(|i| shuffled(i, 20, 7)).collect::<Vec<_>>(),
            (0..20).collect::<Vec<_>>()
        );
    }

    #[test]
    fn animators_combine() {
        let fade = TextAnimator {
            selector: RangeSelector {
                end: Track::fixed(0.5),
                ..Default::default()
            },
            props: TextAnimatorProps {
                opacity: Some(Track::fixed(0.0)),
                position: Some(Track::fixed(Vec2::new(0.0, 20.0))),
                ..Default::default()
            },
            ..Default::default()
        };
        let grow = TextAnimator {
            props: TextAnimatorProps {
                scale: Some(Track::fixed(2.0)),
                ..Default::default()
            },
            ..Default::default()
        };
        let at = |c| UnitIndex {
            char: c,
            chars: 4,
            word: 0,
            words: 1,
            line: 0,
            lines: 1,
        };
        let first = glyph_change(&[fade.clone(), grow.clone()], at(0), ctx());
        assert_eq!(first.opacity, 0.0);
        assert_eq!(first.offset, Vec2::new(0.0, 20.0));
        assert_eq!(first.scale, 2.0);
        let last = glyph_change(&[fade, grow], at(3), ctx());
        assert_eq!(last.opacity, 1.0);
        assert_eq!(last.offset, Vec2::ZERO);
    }
}
