//! Gold's text effects: Text Spacing, Text Transform and GM Text Animator. The transform pair
//! gives each contour, letter, word or line a range amount (the shared stagger), optionally pushes
//! it through one of GM Text Animator's curves, and moves, turns, scales and fades that piece by
//! it (`SceneElementType` text rendering and `com.goldmotion.textanim.GmCurve`).

use mz_model::content::Content;
use mz_model::{Affine2, Color, Element, EvalCtx, Vec2};

use super::stagger::{shuffle_seed, Shape, Stagger, TEXT_SEED};
use super::{find, values, Params};

pub(crate) const TEXT_SPACING: &str = "com.alightcreative.effects.textspacing";
pub(crate) const TEXT_TRANSFORM: &str = "com.alightcreative.effects.texttransform";
pub(crate) const TEXT_ANIMATOR: &str = "com.goldmotion.effects.aetextbounce";

/// Text Spacing on a text element: letter spacing added (ems) and line spacing scaled.
pub(crate) fn spacing(el: &mut Element, ctx: EvalCtx) -> bool {
    let Some(inst) = find(el, TEXT_SPACING) else {
        return false;
    };
    let v = values(inst, ctx);
    let p = Params(&v);
    let Content::Text(t) = &mut el.content else {
        return false;
    };
    let (letter, line) = (p.f("letterspacing", 0.0), p.f("linespacing", 1.0));
    let ls = t.style.letter_spacing.sample(ctx) + letter;
    let lh = t.style.line_spacing.sample(ctx) * line;
    t.style.letter_spacing = mz_model::Track::fixed(ls);
    t.style.line_spacing = mz_model::Track::fixed(lh);
    true
}

/// What one amount counts.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Component {
    Whole,
    Contour,
    Letter,
    Word,
    Line,
}

/// GM Text Animator's curve settings.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Curve {
    pub(crate) preset: i32,
    pub(crate) freq: f32,
    pub(crate) damping: f32,
    pub(crate) overshoot: f32,
    pub(crate) phase: f32,
    pub(crate) backward: bool,
    pub(crate) hold: f32,
    pub(crate) secondary: f32,
}

impl Curve {
    fn freq(f: f32) -> f32 {
        if f <= 0.0 {
            2.0
        } else {
            f.min(24.0)
        }
    }

    /// The curve at progress `p` (0..1 in; the result may overshoot).
    pub(crate) fn apply(&self, p: f32) -> f32 {
        let mut p = p.clamp(0.0, 1.0);
        if self.backward {
            p = 1.0 - p;
        }
        if self.hold > 0.0 {
            let k = 1.0 - self.hold.clamp(0.0, 0.9);
            if k > 0.001 {
                p = (p / k).clamp(0.0, 1.0);
            }
        }
        let v = if self.preset <= 0 {
            p
        } else {
            shape(
                self.preset,
                self.freq,
                self.damping,
                self.overshoot,
                self.phase,
                p,
            )
        };
        if self.secondary <= 0.0 {
            return v;
        }
        let tau = std::f64::consts::TAU;
        let decay = (1.0 - p).powf(self.damping.clamp(0.0, 1.0) * 2.0 + 1.0);
        let wave = ((Self::freq(self.freq) as f64 * tau * 2.5 * p as f64) + self.phase as f64 * tau)
            .sin() as f32;
        v + self.secondary * decay * wave
    }
}

/// The 12 GM curves (`GmCurve.shape`).
fn shape(preset: i32, freq: f32, damping: f32, overshoot: f32, phase: f32, p: f32) -> f32 {
    use std::f64::consts::{PI, TAU};
    let p = p.clamp(0.0, 1.0);
    let f = Curve::freq(freq) as f64;
    let damp = damping.clamp(0.0, 1.0);
    let k = damp * 3.0 + 1.0;
    let amp = overshoot.clamp(0.0, 3.0);
    let q = 1.0 - p;
    let decay = q.powf(k);
    let (pd, ph) = (p as f64, phase as f64 * TAU);
    let arg = f * TAU * pd + ph;
    let (cos, sin) = (arg.cos() as f32, arg.sin() as f32);
    match preset {
        1 => decay * cos.abs() * amp,
        2 => 1.0 - decay * ((f * TAU * q as f64 + ph).cos() as f32).abs() * amp,
        3 => decay * cos * amp,
        4 => {
            let s = amp * 1.70158;
            let x = p - 1.0;
            1.0 - ((s + 1.0) * x * x * x + 1.0 + s * x * x)
        }
        5 => {
            let s = amp * 0.35;
            q * (1.0 - s) + q * cos * s
        }
        6 => sin * amp,
        7 => ((f * PI * pd + ph).sin().abs() as f32) * q * amp,
        8 => q.sqrt() * sin * amp,
        9 => {
            let r = -((damp * 2.0 + 1.0) * 5.0);
            let (e, e1) = ((r * p).exp(), r.exp());
            let d = 1.0 - e1;
            if d.abs() < 1e-6 {
                q
            } else {
                (e - e1) / d
            }
        }
        10 => {
            let r = -((damp + 1.0) * 10.0);
            let (e, e1) = (2f32.powf(r * q), 2f32.powf(r));
            let d = 1.0 - e1;
            if d.abs() < 1e-6 {
                p
            } else {
                (e - e1) / d
            }
        }
        11 => ((pd * PI).sin() as f32) * sin * amp,
        12 => {
            let w = f * PI;
            let a = ((w * q as f64).cos() as f32).abs() * 0.65;
            let b = ((w * 0.5 * q as f64).cos() as f32).abs() * 0.35;
            1.0 - decay * (a + b) * amp
        }
        _ => p,
    }
}

/// Text Transform or GM Text Animator, resolved for one frame.
#[derive(Clone, Debug, PartialEq)]
pub(crate) struct TextFx {
    pub(crate) stagger: Stagger,
    pub(crate) component: Component,
    /// Anchor "Layer": pieces turn and scale around the layer's origin, not their own centre.
    pub(crate) around_layer: bool,
    pub(crate) offset: Vec2,
    pub(crate) angle: f32,
    pub(crate) scale: f32,
    pub(crate) stretch: f32,
    pub(crate) alpha: f32,
    pub(crate) fill: Option<Color>,
    pub(crate) curve: Curve,
}

/// One piece's change: `m` maps the piece within the layer (local px).
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Piece {
    pub(crate) m: Affine2,
    pub(crate) opacity: f32,
    /// Fill colour and how much of it replaces the piece's own.
    pub(crate) fill: Option<(Color, f32)>,
}

impl TextFx {
    /// The element's first enabled Text Transform or GM Text Animator (Gold applies one).
    pub(crate) fn of(el: &Element, ctx: EvalCtx) -> Option<TextFx> {
        let inst = el
            .effects
            .iter()
            .find(|e| e.enabled && (e.effect == TEXT_TRANSFORM || e.effect == TEXT_ANIMATOR))?;
        let gm = inst.effect == TEXT_ANIMATOR;
        let v = values(inst, ctx);
        let p = Params(&v);
        let [ox, oy] = p.v2("offset", if gm { [0.0, -150.0] } else { [0.0, 0.0] });
        let fill = p.rgba("fillColor", [0.0, 1.0, 0.0, 1.0]);
        Some(TextFx {
            stagger: Stagger {
                start: p.f("start", 0.0),
                end: p.f("end", 1.0),
                phase: p.f("phase", 0.0),
                ease_in: p.f("easeIn", 0.0),
                ease_out: p.f("easeOut", 0.0),
                overlap: p.f("overlap", 0.0),
                shape: Shape::text(p.i("shape", if gm { 1 } else { 0 })),
                invert: false,
                shuffle: p
                    .b("randomOrder", false)
                    .then(|| shuffle_seed(p.f("seed", 0.0), TEXT_SEED)),
            },
            component: match p.i("component", 1) {
                0 if gm => Component::Whole,
                0 => Component::Contour,
                2 => Component::Word,
                3 => Component::Line,
                _ => Component::Letter,
            },
            around_layer: p.i("anchor", if gm { 1 } else { 0 }) == 0,
            offset: Vec2::new(ox, oy),
            angle: p.f("angle", 0.0),
            scale: p.f("scale", 0.0),
            stretch: p.f("stretch", 0.0),
            alpha: p.f("alpha", 0.0),
            fill: p
                .b("useFillColor", false)
                .then(|| Color::rgba(fill[0], fill[1], fill[2], 1.0)),
            curve: Curve {
                preset: p.i("gmPreset", 0),
                freq: p.f("gmFreq", 2.0),
                damping: p.f("gmDamping", 0.35),
                overshoot: p.f("gmOvershoot", 1.0),
                phase: p.f("gmPhase", 0.0),
                backward: p.i("gmDirection", 0) == 1,
                hold: p.f("gmHold", 0.0),
                secondary: p.f("gmSecondary", 0.0),
            },
        })
    }

    /// The amount for each of `n` pieces.
    pub(crate) fn amounts(&self, n: usize) -> Vec<f32> {
        self.stagger
            .amounts(n)
            .into_iter()
            .map(|v| self.curve.apply(v))
            .collect()
    }

    /// The change for a piece centred on `centre` (local px) at amount `v`.
    pub(crate) fn piece(&self, v: f32, centre: Vec2) -> Piece {
        let s = 1.0 + self.scale * v;
        let (sx, sy) = (s, s + self.stretch * v);
        let turn = Affine2::rotate_deg(self.angle * v).then_after(Affine2::scale(sx, sy));
        let shift = Affine2::translate(self.offset.x * v, self.offset.y * v);
        let m = if self.around_layer {
            shift.then_after(turn)
        } else {
            shift
                .then_after(Affine2::translate(centre.x, centre.y))
                .then_after(turn)
                .then_after(Affine2::translate(-centre.x, -centre.y))
        };
        let opacity = if self.alpha < 0.0 {
            1.0 + self.alpha * v
        } else {
            1.0 - (1.0 - v) * self.alpha
        };
        Piece {
            m,
            opacity: opacity.clamp(0.0, 1.0),
            fill: self.fill.map(|c| (c, v.clamp(0.0, 1.0))),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn curves_start_and_settle_like_gold() {
        let c = |preset| Curve {
            preset,
            freq: 2.0,
            damping: 0.35,
            overshoot: 1.0,
            phase: 0.0,
            backward: false,
            hold: 0.0,
            secondary: 0.0,
        };
        // Bounce In: full displacement at the start, none at the end.
        assert!((c(1).apply(0.0) - 1.0).abs() < 1e-5);
        assert!(c(1).apply(1.0).abs() < 1e-5);
        // Back overshoots past its landing (below 0) on the way.
        assert!((0..100).any(|i| c(4).apply(i as f32 / 100.0) < 0.0));
        // Wave keeps moving: the sine of the phase.
        assert!((c(6).apply(0.125) - 1.0).abs() < 1e-4);
        // Smooth Settle and Expo Snap run 1 → 0 and 0 → 1.
        assert!((c(9).apply(0.0) - 1.0).abs() < 1e-5 && c(9).apply(1.0).abs() < 1e-5);
        assert!(c(10).apply(0.0).abs() < 1e-5 && (c(10).apply(1.0) - 1.0).abs() < 1e-5);
        // No preset: the amount itself.
        assert_eq!(c(0).apply(0.3), 0.3);
        let back = Curve {
            backward: true,
            ..c(0)
        };
        assert!((back.apply(0.3) - 0.7).abs() < 1e-6);
    }

    #[test]
    fn pieces_move_turn_and_fade_by_their_amount() {
        let fx = TextFx {
            stagger: Stagger::default(),
            component: Component::Letter,
            around_layer: false,
            offset: Vec2::new(0.0, -100.0),
            angle: 90.0,
            scale: 1.0,
            stretch: 0.0,
            alpha: 1.0,
            fill: None,
            curve: Curve {
                preset: 0,
                freq: 2.0,
                damping: 0.35,
                overshoot: 1.0,
                phase: 0.0,
                backward: false,
                hold: 0.0,
                secondary: 0.0,
            },
        };
        let none = fx.piece(0.0, Vec2::new(10.0, 0.0));
        assert_eq!(none.m.apply(Vec2::new(10.0, 0.0)), Vec2::new(10.0, 0.0));
        assert_eq!(none.opacity, 0.0);
        let full = fx.piece(1.0, Vec2::new(10.0, 0.0));
        // The centre only moves by the offset; turning and scaling happen around it.
        let c = full.m.apply(Vec2::new(10.0, 0.0));
        assert!(
            (c.x - 10.0).abs() < 1e-4 && (c.y + 100.0).abs() < 1e-4,
            "{c:?}"
        );
        assert_eq!(full.opacity, 1.0);
    }
}
