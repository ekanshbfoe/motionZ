//! A layer in a scene (spec 05 §5).

use serde::{Deserialize, Serialize};

use mz_time::{Lifespan, Ms};

use crate::content::Content;
use crate::effect::EffectInstance;
use crate::ids::Id;
use crate::paint::{BlendMode, Decorations};
use crate::track::EvalCtx;
use crate::transform::Transform;

/// Timeline colour label.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub enum Label {
    #[default]
    None,
    Red,
    Orange,
    Yellow,
    Green,
    Teal,
    Blue,
    Purple,
    Pink,
    Gray,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Element {
    pub id: Id,
    #[serde(default)]
    pub name: String,
    /// Start and end on the parent scene's timeline.
    pub span: Lifespan,
    #[serde(default, skip_serializing_if = "is_false")]
    pub hidden: bool,
    #[serde(default, skip_serializing_if = "is_false")]
    pub locked: bool,
    #[serde(default, skip_serializing_if = "is_default_label")]
    pub label: Label,
    /// Layer parenting: follows this element's transform (same scene). Not nesting.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub parent: Option<Id>,
    /// Pieces of one clip cut apart share a lane: the timeline shows them on one row.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub lane: Option<Id>,
    #[serde(default)]
    pub transform: Transform,
    #[serde(default, skip_serializing_if = "is_normal")]
    pub blend: BlendMode,
    /// Visible only where the element directly below is opaque (a clipping mask).
    #[serde(default, skip_serializing_if = "is_false")]
    pub clip_to_below: bool,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub effects: Vec<EffectInstance>,
    #[serde(default, skip_serializing_if = "Decorations::is_empty")]
    pub decorations: Decorations,
    /// Rides along another element's outline (P14 path-follow).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub follow: Option<PathFollow>,
    pub content: Content,
}

/// Places an element on another element's outline: its position becomes the point `progress`
/// (0..1 of the length) along the path, in the scene; with `orient` it also turns with the path.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PathFollow {
    /// A shape element in the same scene.
    pub path: Id,
    pub progress: crate::Track<f32>,
    #[serde(default)]
    pub orient: bool,
}

fn is_false(b: &bool) -> bool {
    !*b
}

fn is_normal(b: &BlendMode) -> bool {
    *b == BlendMode::Normal
}

fn is_default_label(l: &Label) -> bool {
    *l == Label::None
}

impl Element {
    pub fn new(name: impl Into<String>, span: Lifespan, content: Content) -> Self {
        Element {
            id: Id::new(),
            name: name.into(),
            span,
            hidden: false,
            locked: false,
            label: Label::None,
            parent: None,
            lane: None,
            transform: Transform::default(),
            blend: BlendMode::Normal,
            clip_to_below: false,
            effects: Vec::new(),
            decorations: Decorations::default(),
            follow: None,
            content,
        }
    }

    /// Evaluation context at parent-timeline time `t` (ms, may be fractional).
    pub fn ctx_at(&self, t: f64) -> EvalCtx {
        EvalCtx::new(
            self.span.fraction_f(t),
            (t - self.span.start as f64) / 1000.0,
        )
    }

    pub fn is_active_at(&self, t: Ms) -> bool {
        !self.hidden && self.span.contains(t)
    }

    /// Whether anything about this element changes over time (cache invalidation, thumbnails).
    pub fn is_time_dependent(&self) -> bool {
        use crate::content::Content as C;
        self.transform.is_animated()
            || self
                .effects
                .iter()
                .any(|e| e.params.values().any(|p| p.is_animated()))
            || matches!(self.content, C::Media(_) | C::Group(_) | C::Audio(_))
    }
}
