//! Fills, edge decorations and blending (spec 05 §6.2–6.4).

use serde::{Deserialize, Serialize};

use crate::ids::Id;
use crate::math::{Color, Vec2};
use crate::timing::ClipTiming;
use crate::track::Track;

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum Fit {
    /// Cover the bounds, cropping overflow (keeps aspect).
    #[default]
    Fill,
    /// Show everything, letterboxed (keeps aspect).
    Fit,
    /// Map to the bounds exactly (ignores aspect).
    Stretch,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum GradientKind {
    #[default]
    Linear,
    Radial,
    Sweep,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct GradientStop {
    /// 0..1 along the gradient.
    pub at: f32,
    pub color: Track<Color>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Gradient {
    pub kind: GradientKind,
    pub stops: Vec<GradientStop>,
    /// Start and end points, normalised to the element bounds (0,0 top-left … 1,1 bottom-right).
    pub start: Track<Vec2>,
    pub end: Track<Vec2>,
}

impl Default for Gradient {
    fn default() -> Self {
        Gradient {
            kind: GradientKind::Linear,
            stops: vec![
                GradientStop {
                    at: 0.0,
                    color: Track::fixed(Color::BLACK),
                },
                GradientStop {
                    at: 1.0,
                    color: Track::fixed(Color::WHITE),
                },
            ],
            start: Track::fixed(Vec2::new(0.0, 0.5)),
            end: Track::fixed(Vec2::new(1.0, 0.5)),
        }
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, Default)]
#[serde(tag = "type", rename_all = "camelCase")]
pub enum Fill {
    #[default]
    None,
    Solid {
        color: Track<Color>,
    },
    Gradient(Gradient),
    /// An image or video drawn inside the shape or text.
    Media {
        media: Id,
        fit: Fit,
        timing: ClipTiming,
    },
}

impl Fill {
    pub fn solid(color: Color) -> Self {
        Fill::Solid {
            color: Track::fixed(color),
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum StrokeAlign {
    Inside,
    #[default]
    Center,
    Outside,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum LineCap {
    Butt,
    #[default]
    Round,
    Square,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum LineJoin {
    Miter,
    #[default]
    Round,
    Bevel,
}

/// Decoration drawn at an open path's start or end.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum LineEnd {
    #[default]
    None,
    Arrow,
    ArrowFilled,
    Bar,
    Square,
    SquareFilled,
    Diamond,
    DiamondFilled,
    Circle,
    CircleFilled,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Stroke {
    pub color: Track<Color>,
    pub width: Track<f32>,
    #[serde(default)]
    pub align: StrokeAlign,
    #[serde(default)]
    pub cap: LineCap,
    #[serde(default)]
    pub join: LineJoin,
    /// Dash and gap lengths in px; empty = solid.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub dashes: Vec<f32>,
    #[serde(default)]
    pub dash_offset: Track<f32>,
    #[serde(default)]
    pub start: LineEnd,
    #[serde(default)]
    pub end: LineEnd,
    /// Size of line-end decorations relative to the stroke width.
    #[serde(default = "end_scale")]
    pub end_scale: f32,
    /// Draw only part of the path: 0..1 fractions of its length ("trim paths").
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub trim: Option<Trim>,
}

fn end_scale() -> f32 {
    1.5
}

impl Stroke {
    pub fn solid(color: Color, width: f32) -> Self {
        Stroke {
            color: Track::fixed(color),
            width: Track::fixed(width),
            align: StrokeAlign::Center,
            cap: LineCap::Round,
            join: LineJoin::Round,
            dashes: Vec::new(),
            dash_offset: Track::fixed(0.0),
            start: LineEnd::None,
            end: LineEnd::None,
            end_scale: end_scale(),
            trim: None,
        }
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Trim {
    pub start: Track<f32>,
    pub end: Track<f32>,
    /// Shifts both ends along a closed path, in fractions of its length.
    pub offset: Track<f32>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Border {
    pub color: Track<Color>,
    pub width: Track<f32>,
    pub align: StrokeAlign,
    /// 0 = hard edge, 1 = fully feathered.
    pub softness: Track<f32>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Shadow {
    pub color: Track<Color>,
    pub offset: Track<Vec2>,
    pub blur: Track<f32>,
    pub spread: Track<f32>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Glow {
    pub color: Track<Color>,
    pub radius: Track<f32>,
    pub intensity: Track<f32>,
}

/// Edge effects drawn around an element's alpha shape, in this order: shadow, glow, the element
/// (its fill and stroke), borders. Shadow, glow and borders follow the alpha of fill and stroke
/// together.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct Decorations {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub stroke: Option<Stroke>,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub borders: Vec<Border>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub shadow: Option<Shadow>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub glow: Option<Glow>,
}

impl Decorations {
    pub fn is_empty(&self) -> bool {
        self.stroke.is_none()
            && self.borders.is_empty()
            && self.shadow.is_none()
            && self.glow.is_none()
    }
}

/// How an element is composited onto what is below it (spec 05 §6.3).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum BlendMode {
    #[default]
    Normal,
    Darken,
    Multiply,
    ColorBurn,
    LinearBurn,
    DarkerColor,
    Lighten,
    Screen,
    ColorDodge,
    LinearDodge,
    LighterColor,
    Overlay,
    SoftLight,
    HardLight,
    VividLight,
    LinearLight,
    PinLight,
    HardMix,
    Difference,
    Exclusion,
    Subtract,
    Divide,
    Hue,
    Saturation,
    Color,
    Luminosity,
    /// Keeps what is below only where this element is opaque.
    Mask,
    /// Cuts this element's shape out of what is below.
    Cutout,
    /// Keeps only pixels where this element and what is below are both opaque.
    Intersect,
}

impl BlendMode {
    pub const ALL: [BlendMode; 29] = [
        BlendMode::Normal,
        BlendMode::Darken,
        BlendMode::Multiply,
        BlendMode::ColorBurn,
        BlendMode::LinearBurn,
        BlendMode::DarkerColor,
        BlendMode::Lighten,
        BlendMode::Screen,
        BlendMode::ColorDodge,
        BlendMode::LinearDodge,
        BlendMode::LighterColor,
        BlendMode::Overlay,
        BlendMode::SoftLight,
        BlendMode::HardLight,
        BlendMode::VividLight,
        BlendMode::LinearLight,
        BlendMode::PinLight,
        BlendMode::HardMix,
        BlendMode::Difference,
        BlendMode::Exclusion,
        BlendMode::Subtract,
        BlendMode::Divide,
        BlendMode::Hue,
        BlendMode::Saturation,
        BlendMode::Color,
        BlendMode::Luminosity,
        BlendMode::Mask,
        BlendMode::Cutout,
        BlendMode::Intersect,
    ];

    /// Whether the GPU fixed-function blender can do it, or a shader must read the backdrop.
    pub fn is_fixed_function(self) -> bool {
        matches!(
            self,
            BlendMode::Normal
                | BlendMode::Screen
                | BlendMode::LinearDodge
                | BlendMode::Multiply
                | BlendMode::Darken
                | BlendMode::Lighten
                | BlendMode::Mask
                | BlendMode::Cutout
                | BlendMode::Intersect
        )
    }
}
