//! An effect applied to an element (spec 05 §6.11). Effect definitions live in `mz-effects`;
//! the document only stores which effect, in what order, and its parameter values.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use crate::ids::Id;
use crate::math::{Color, Quat, Vec2, Vec3, Vec4};
use crate::track::Track;

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", content = "v", rename_all = "camelCase")]
pub enum Param {
    Float(Track<f32>),
    Int(i64),
    Bool(bool),
    Color(Track<Color>),
    Vec2(Track<Vec2>),
    Vec3(Track<Vec3>),
    Vec4(Track<Vec4>),
    Quat(Track<Quat>),
    /// One of a fixed set of option ids.
    Choice(String),
    Text(String),
    /// An image from the project's media table.
    Media(Option<Id>),
    /// Another element of the same scene (e.g. a displacement or matte source).
    Layer(Option<Id>),
}

impl Param {
    pub fn is_animated(&self) -> bool {
        match self {
            Param::Float(t) => t.is_animated(),
            Param::Color(t) => t.is_animated(),
            Param::Vec2(t) => t.is_animated(),
            Param::Vec3(t) => t.is_animated(),
            Param::Vec4(t) => t.is_animated(),
            Param::Quat(t) => t.is_animated(),
            _ => false,
        }
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct EffectInstance {
    pub id: Id,
    /// Registry id of the effect definition, e.g. `blur.gaussian`.
    pub effect: String,
    #[serde(default = "yes")]
    pub enabled: bool,
    /// Parameters missing here take the definition's defaults.
    #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
    pub params: BTreeMap<String, Param>,
}

fn yes() -> bool {
    true
}

impl EffectInstance {
    pub fn new(effect: impl Into<String>) -> Self {
        EffectInstance {
            id: Id::new(),
            effect: effect.into(),
            enabled: true,
            params: BTreeMap::new(),
        }
    }

    pub fn with(mut self, name: impl Into<String>, value: Param) -> Self {
        self.params.insert(name.into(), value);
        self
    }
}
