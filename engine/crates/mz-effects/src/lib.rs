//! Effect definitions (ADR-0015). Each effect is a TOML manifest in `engine/effects/`: its
//! parameters and an ordered list of passes, each a GLSL ES 3.0 body over an original prelude or
//! a built-in pass. The renderer turns a document [`EffectInstance`] plus a definition into GPU
//! passes; this crate owns the definitions, parameter evaluation and shader assembly.

use std::collections::BTreeMap;
use std::sync::OnceLock;

use mz_model::effect::{EffectInstance, Param};
use mz_model::{Color, EvalCtx, Id, Track, Vec2};
use serde::Deserialize;

pub mod am;
pub mod cost;
pub mod cube;
pub mod l10n;
pub mod presets;

pub(crate) mod sources {
    include!(concat!(env!("OUT_DIR"), "/sources.rs"));
}

/// How a float parameter's value is measured.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Unit {
    /// A plain number.
    #[default]
    None,
    /// Scene pixels: scaled to output pixels at render time.
    Px,
    /// Degrees (passed to shaders in radians).
    Deg,
}

#[derive(Clone, Debug, PartialEq, Deserialize)]
#[serde(tag = "type", rename_all = "lowercase")]
pub enum ParamKind {
    Float {
        default: f32,
        min: f32,
        max: f32,
        #[serde(default)]
        unit: Unit,
    },
    Int {
        default: i64,
        min: i64,
        max: i64,
    },
    Bool {
        default: bool,
    },
    Color {
        /// Straight RGBA.
        default: [f32; 4],
        /// Whether the alpha can be edited (some Gold colours are opaque only).
        #[serde(default = "yes")]
        alpha: bool,
    },
    /// A position in the layer, 0..1 from the top left.
    Point {
        default: [f32; 2],
    },
    /// A position in layer pixels from the layer's centre, y down (Gold `point`); handed to the
    /// shader unchanged.
    Offset {
        default: [f32; 2],
        #[serde(default)]
        min: Option<[f32; 2]>,
        #[serde(default)]
        max: Option<[f32; 2]>,
    },
    Choice {
        options: Vec<String>,
        #[serde(default)]
        default: usize,
        /// What the shader receives for each option (Gold choice values); the index without.
        #[serde(default)]
        values: Vec<i32>,
        /// Parameters each option shows (Gold `enableTargets`); empty shows all.
        #[serde(default)]
        targets: Vec<Vec<String>>,
    },
    /// Three numbers (Gold `xyz`): a rotation in degrees, a position or a scale.
    Vec3 {
        default: [f32; 3],
    },
    /// A 3-D orientation (Gold `orient`), handed to the shader as a rotation matrix.
    Orient {
        #[serde(default)]
        invert: bool,
    },
    /// A hue and strength picked on a colour wheel (Gold `hue-disc`), as an RGB tint.
    Hue {
        #[serde(default)]
        bias: bool,
    },
    /// A heading or a hint between parameters; carries no value.
    Label {
        #[serde(default)]
        tip: bool,
    },
    /// Another element, rendered alone (mattes, displacement sources).
    Layer,
    /// A `.cube` colour table from the project's media.
    Lut,
}

#[derive(Clone, Debug, PartialEq, Deserialize)]
pub struct ParamDef {
    pub name: String,
    #[serde(default)]
    pub label: String,
    #[serde(flatten)]
    pub kind: ParamKind,
    #[serde(default)]
    pub ui: ParamUi,
}

/// How a number is shown to the user; the value itself is unchanged.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub enum Display {
    #[default]
    Number,
    Integer,
    /// 0..1 shown as 0..100 %.
    Percent,
    /// 0..1 relative to the layer, shown as %.
    RelativePercent,
    Angle,
    AngleRange,
    Seconds,
    Frames,
    Hz,
    Rpm,
    Kelvin,
}

/// Editing hints for a parameter (Gold slider attributes, visibility).
#[derive(Clone, Debug, Default, PartialEq, Deserialize)]
pub struct ParamUi {
    #[serde(default)]
    pub step: Option<f32>,
    #[serde(default)]
    pub display: Display,
    /// Marks on the slider, and values it snaps to.
    #[serde(default)]
    pub ticks: Vec<f32>,
    #[serde(default)]
    pub snap: Vec<f32>,
    #[serde(default)]
    pub logscale: bool,
    /// Gold's `enabled="false"`: kept for the shader, not shown.
    #[serde(default)]
    pub hidden: bool,
    /// Parameters a switch shows while it is on (Gold `enableTargets`).
    #[serde(default)]
    pub targets: Vec<String>,
}

/// What a pass reads as its main input.
#[derive(Clone, Debug, PartialEq, Eq, Default, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Input {
    /// The previous pass's output (the layer itself for the first pass).
    #[default]
    Prev,
    /// The layer as it was before the effect.
    Src,
}

#[derive(Clone, Debug, PartialEq, Deserialize)]
#[serde(untagged)]
pub enum PassKind {
    /// A fragment body defining `vec4 effect(vec2 uv)`.
    Glsl { glsl: String },
    /// The engine's Gaussian blur; `sigma` names a px parameter (the blur radius), halved to a
    /// standard deviation, or is a number.
    Blur { blur: String },
    /// Re-renders the element at other times (reads parameters by fixed names; see [`TimeOp`]).
    /// Earlier effects in the chain do not apply to the re-rendered frames.
    Time { time: TimeOp },
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum TimeOp {
    /// `count` copies, `delay` ms apart, each `decay` times as opaque as the one after it.
    Echo,
    /// Holds frames at `fps` frames per second.
    Posterize,
    /// `count` extra copies, each stepped by (`offset_x`, `offset_y`) scene px, `scale`,
    /// `rotation` degrees and `delay` ms from the one before, faded by `fade` per step.
    Repeat,
}

impl TimeOp {
    fn params(self) -> &'static [&'static str] {
        match self {
            TimeOp::Echo => &["count", "delay", "decay"],
            TimeOp::Posterize => &["fps"],
            TimeOp::Repeat => &[
                "count", "offset_x", "offset_y", "scale", "rotation", "fade", "delay",
            ],
        }
    }
}

#[derive(Clone, Debug, PartialEq, Deserialize)]
pub struct PassDef {
    #[serde(flatten)]
    pub kind: PassKind,
    #[serde(default)]
    pub input: Input,
    /// Keeps this pass's output under a name later passes can sample as `mz_buffer_<name>`.
    #[serde(default)]
    pub save: Option<String>,
    /// Buffers (saved earlier) this pass samples.
    #[serde(default)]
    pub buffers: Vec<String>,
}

/// Extra room around the layer the effect draws into: `fixed` px, plus `scale` × the named px
/// parameter, plus `relative` × the element's larger side (effects that move content outward,
/// such as spin and zoom blurs).
#[derive(Clone, Debug, Default, PartialEq, Deserialize)]
pub struct Margin {
    #[serde(default)]
    pub param: Option<String>,
    #[serde(default = "one")]
    pub scale: f32,
    #[serde(default)]
    pub fixed: f32,
    #[serde(default)]
    pub relative: f32,
}

fn one() -> f32 {
    1.0
}

fn yes() -> bool {
    true
}

#[derive(Clone, Debug, PartialEq, Deserialize)]
pub struct EffectDef {
    pub id: String,
    pub name: String,
    pub category: String,
    #[serde(default)]
    pub description: String,
    #[serde(default)]
    pub tags: Vec<String>,
    /// Where a converted effect came from (Gold XML path); empty for our own.
    #[serde(default)]
    pub origin: String,
    /// Internal or deprecated: renders in old projects, not offered in the browser.
    #[serde(default)]
    pub hidden: bool,
    #[serde(default, rename = "param")]
    pub params: Vec<ParamDef>,
    #[serde(default)]
    pub margin: Margin,
    #[serde(default, rename = "pass")]
    pub passes: Vec<PassDef>,
    /// Shader helpers shared by this effect's passes.
    #[serde(default)]
    pub common: String,
    /// A Gold Motion effect run by the AM runtime (ADR-0024).
    #[serde(skip)]
    pub am: Option<std::sync::Arc<am::AmEffect>>,
}

/// A parameter's value for one frame, as handed to a shader.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Value {
    Float(f32),
    Int(i32),
    Bool(bool),
    Vec2([f32; 2]),
    Vec3([f32; 3]),
    Vec4([f32; 4]),
    /// Column-major.
    Mat4([f32; 16]),
    /// An element to render alone (None = not set).
    Layer(Option<Id>),
    /// A LUT media item (None = not set).
    Lut(Option<Id>),
}

#[derive(Debug, PartialEq, Eq)]
pub struct DefError(pub String);

impl std::fmt::Display for DefError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for DefError {}

impl EffectDef {
    pub fn parse(toml_src: &str) -> Result<EffectDef, DefError> {
        let def: EffectDef = toml::from_str(toml_src).map_err(|e| DefError(e.to_string()))?;
        def.validate()?;
        Ok(def)
    }

    fn validate(&self) -> Result<(), DefError> {
        let err = |m: String| Err(DefError(format!("{}: {m}", self.id)));
        if self.passes.is_empty() {
            return err("no passes".into());
        }
        let mut names = std::collections::BTreeSet::new();
        for p in &self.params {
            if !p
                .name
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || c == '_')
            {
                return err(format!("bad parameter name {}", p.name));
            }
            if !names.insert(p.name.as_str()) {
                return err(format!("duplicate parameter {}", p.name));
            }
            match &p.kind {
                ParamKind::Float {
                    default, min, max, ..
                } if !(min <= default && default <= max) => {
                    return err(format!("{} default outside its range", p.name));
                }
                ParamKind::Int { default, min, max } if !(min <= default && default <= max) => {
                    return err(format!("{} default outside its range", p.name));
                }
                ParamKind::Choice {
                    options, default, ..
                } if *default >= options.len() => {
                    return err(format!("{} default is not an option", p.name));
                }
                _ => {}
            }
        }
        let px = |n: &str| {
            self.params
                .iter()
                .any(|p| p.name == n && matches!(p.kind, ParamKind::Float { unit: Unit::Px, .. }))
        };
        if let Some(m) = &self.margin.param {
            if !px(m) {
                return err(format!("margin parameter {m} is not a px float"));
            }
        }
        let mut saved = std::collections::BTreeSet::new();
        for (i, pass) in self.passes.iter().enumerate() {
            for b in &pass.buffers {
                if !saved.contains(b.as_str()) {
                    return err(format!("pass {i} reads buffer {b} before it is saved"));
                }
            }
            match &pass.kind {
                PassKind::Glsl { glsl } if !glsl.contains("effect(") => {
                    return err(format!("pass {i} does not define effect()"));
                }
                PassKind::Blur { blur } if blur.parse::<f32>().is_err() && !px(blur) => {
                    return err(format!("pass {i} blurs by {blur}, not a px parameter"));
                }
                PassKind::Time { time } => {
                    for p in time.params() {
                        if self.param(p).is_none() {
                            return err(format!("pass {i} needs a parameter named {p}"));
                        }
                    }
                }
                _ => {}
            }
            if let Some(s) = &pass.save {
                saved.insert(s.as_str());
            }
        }
        Ok(())
    }

    pub fn param(&self, name: &str) -> Option<&ParamDef> {
        self.params.iter().find(|p| p.name == name)
    }

    /// Parameter values of `inst` at `ctx`; `px_scale` converts scene px to output px.
    pub fn values(
        &self,
        inst: &EffectInstance,
        ctx: EvalCtx,
        px_scale: f32,
    ) -> BTreeMap<String, Value> {
        self.params
            .iter()
            .map(|p| {
                (
                    p.name.clone(),
                    value(p, inst.params.get(&p.name), ctx, px_scale),
                )
            })
            .collect()
    }

    /// Bounds margin in output px for these values; `extent` is the element's larger side in
    /// output px.
    pub fn margin_px(&self, values: &BTreeMap<String, Value>, px_scale: f32, extent: f32) -> f32 {
        let from_param = self
            .margin
            .param
            .as_ref()
            .and_then(|n| match values.get(n) {
                Some(Value::Float(v)) => Some(v.abs()),
                _ => None,
            })
            .unwrap_or(0.0);
        self.margin.fixed * px_scale
            + from_param * self.margin.scale
            + self.margin.relative * extent
    }

    /// The complete fragment shader for a GLSL pass.
    pub fn fragment_source(&self, pass: &PassDef) -> Option<String> {
        let PassKind::Glsl { glsl } = &pass.kind else {
            return None;
        };
        let mut s = String::from(PRELUDE);
        for p in &self.params {
            let ty = match p.kind {
                ParamKind::Float { .. } => "float",
                ParamKind::Int { .. } | ParamKind::Choice { .. } => "int",
                ParamKind::Bool { .. } => "bool",
                ParamKind::Color { .. } => "vec4",
                ParamKind::Point { .. } | ParamKind::Offset { .. } => "vec2",
                ParamKind::Vec3 { .. } | ParamKind::Hue { .. } => "vec3",
                ParamKind::Orient { .. } => "mat4",
                ParamKind::Label { .. } => continue,
                ParamKind::Layer => {
                    s.push_str(&format!(
                        "uniform sampler2D p_{0};\nuniform bool p_{0}_set;\n",
                        p.name
                    ));
                    continue;
                }
                ParamKind::Lut => {
                    // Strip lookup with trilinear filtering (two 2D samples blended along blue). The strip is
                    // an uploaded, top-down texture, so it is sampled without `mz_gl`.
                    s.push_str(&format!(
                        "uniform sampler2D p_{0};\nuniform bool p_{0}_set;\nuniform float p_{0}_size;\n\
                         vec3 lut_{0}(vec3 c) {{\n\
                         float n = p_{0}_size;\n\
                         c = clamp(c, 0.0, 1.0) * (n - 1.0);\n\
                         float b0 = floor(c.b), b1 = min(b0 + 1.0, n - 1.0);\n\
                         vec2 uv0 = vec2((c.r + b0 * n + 0.5) / (n * n), (c.g + 0.5) / n);\n\
                         vec2 uv1 = vec2((c.r + b1 * n + 0.5) / (n * n), (c.g + 0.5) / n);\n\
                         return mix(texture(p_{0}, uv0).rgb, texture(p_{0}, uv1).rgb, c.b - b0);\n}}\n",
                        p.name
                    ));
                    continue;
                }
            };
            s.push_str(&format!("uniform {ty} p_{};\n", p.name));
        }
        for b in &pass.buffers {
            s.push_str(&format!(
                "uniform sampler2D u_buf_{b};\nvec4 mz_buffer_{b}(vec2 uv) {{ return texture(u_buf_{b}, mz_gl(uv)); }}\n"
            ));
        }
        s.push_str(&self.common);
        s.push('\n');
        s.push_str(glsl);
        s.push_str(MAIN);
        Some(s)
    }
}

/// Shared by every effect shader. Effect code works in top-left-origin `uv` (0..1) like scene
/// space; textures are stored bottom-up, which `mz_gl` hides. Colours are premultiplied.
pub const PRELUDE: &str = r#"#version 300 es
precision highp float;
precision highp int;
uniform sampler2D u_in;
uniform sampler2D u_src;
uniform vec2 u_size;
uniform vec2 u_texel;
uniform float u_time;
uniform float u_lod;
in vec2 v_uv;
out vec4 o_color;
const float PI = 3.14159265359;
const float TAU = 6.28318530718;
vec2 mz_gl(vec2 uv) { return vec2(uv.x, 1.0 - uv.y); }
vec4 mz_sample(vec2 uv) { return texture(u_in, mz_gl(uv)); }
vec4 mz_src(vec2 uv) { return texture(u_src, mz_gl(uv)); }
vec3 mz_unpremul(vec4 c) { return c.a > 0.0 ? c.rgb / c.a : vec3(0.0); }
float mz_luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
float mz_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123); }
"#;

const MAIN: &str = r#"
void main() {
    o_color = effect(vec2(v_uv.x, 1.0 - v_uv.y));
}
"#;

fn value(def: &ParamDef, p: Option<&Param>, ctx: EvalCtx, px_scale: f32) -> Value {
    match &def.kind {
        ParamKind::Float {
            default,
            min,
            max,
            unit,
        } => {
            let v = match p {
                Some(Param::Float(t)) => t.sample(ctx),
                _ => *default,
            }
            .clamp(*min, *max);
            Value::Float(match unit {
                Unit::None => v,
                Unit::Px => v * px_scale,
                Unit::Deg => v.to_radians(),
            })
        }
        ParamKind::Int { default, min, max } => Value::Int(
            match p {
                Some(Param::Int(i)) => *i,
                Some(Param::Float(t)) => t.sample(ctx).round() as i64,
                _ => *default,
            }
            .clamp(*min, *max) as i32,
        ),
        ParamKind::Bool { default } => Value::Bool(match p {
            Some(Param::Bool(b)) => *b,
            _ => *default,
        }),
        ParamKind::Color { default, .. } => {
            let c: Color = match p {
                Some(Param::Color(t)) => t.sample(ctx),
                _ => Color::rgba(default[0], default[1], default[2], default[3]),
            };
            Value::Vec4([c.r, c.g, c.b, c.a])
        }
        ParamKind::Point { default } => {
            let v: Vec2 = match p {
                Some(Param::Vec2(t)) => t.sample(ctx),
                _ => Vec2::new(default[0], default[1]),
            };
            Value::Vec2([v.x, v.y])
        }
        ParamKind::Offset { default, .. } => {
            let v: Vec2 = match p {
                Some(Param::Vec2(t)) => t.sample(ctx),
                _ => Vec2::new(default[0], default[1]),
            };
            Value::Vec2([v.x, v.y])
        }
        ParamKind::Choice {
            options,
            default,
            values,
            ..
        } => {
            let i = match p {
                Some(Param::Choice(c)) => options.iter().position(|o| o == c).unwrap_or(*default),
                _ => *default,
            };
            Value::Int(values.get(i).copied().unwrap_or(i as i32))
        }
        ParamKind::Vec3 { default } => {
            let v = match p {
                Some(Param::Vec3(t)) => t.sample(ctx),
                _ => mz_model::Vec3::new(default[0], default[1], default[2]),
            };
            Value::Vec3([v.x, v.y, v.z])
        }
        ParamKind::Orient { invert } => {
            let q = match p {
                Some(Param::Quat(t)) => t.sample(ctx),
                _ => mz_model::Quat::IDENTITY,
            };
            Value::Mat4(quat_matrix(q, *invert))
        }
        ParamKind::Hue { .. } => {
            // A point on the colour wheel: angle is the hue, distance the strength.
            let v = match p {
                Some(Param::Vec2(t)) => t.sample(ctx),
                _ => Vec2::new(0.0, 0.0),
            };
            Value::Vec3(hue_tint(v.x, v.y))
        }
        ParamKind::Label { .. } => Value::Bool(false),
        ParamKind::Layer => Value::Layer(match p {
            Some(Param::Layer(id)) => *id,
            _ => None,
        }),
        ParamKind::Lut => Value::Lut(match p {
            Some(Param::Media(id)) => *id,
            _ => None,
        }),
    }
}

/// The rotation matrix (column-major) of a unit quaternion; `invert` gives the inverse.
fn quat_matrix(q: mz_model::Quat, invert: bool) -> [f32; 16] {
    let (x, y, z, w) = if invert {
        (-q.x, -q.y, -q.z, q.w)
    } else {
        (q.x, q.y, q.z, q.w)
    };
    let (xx, yy, zz) = (x * x, y * y, z * z);
    let (xy, xz, yz) = (x * y, x * z, y * z);
    let (wx, wy, wz) = (w * x, w * y, w * z);
    [
        1.0 - 2.0 * (yy + zz),
        2.0 * (xy + wz),
        2.0 * (xz - wy),
        0.0,
        2.0 * (xy - wz),
        1.0 - 2.0 * (xx + zz),
        2.0 * (yz + wx),
        0.0,
        2.0 * (xz + wy),
        2.0 * (yz - wx),
        1.0 - 2.0 * (xx + yy),
        0.0,
        0.0,
        0.0,
        0.0,
        1.0,
    ]
}

/// RGB offset for a colour-wheel pick at `degrees` with `strength` 0..1 (zero at the centre).
fn hue_tint(degrees: f32, strength: f32) -> [f32; 3] {
    let h = degrees.rem_euclid(360.0) / 60.0;
    let x = 1.0 - (h % 2.0 - 1.0).abs();
    let (r, g, b) = match h as i32 {
        0 => (1.0, x, 0.0),
        1 => (x, 1.0, 0.0),
        2 => (0.0, 1.0, x),
        3 => (0.0, x, 1.0),
        4 => (x, 0.0, 1.0),
        _ => (1.0, 0.0, x),
    };
    let s = strength.clamp(0.0, 1.0);
    [r * s, g * s, b * s]
}

impl ParamKind {
    /// The stored value a new instance starts with; None for kinds without one (labels).
    pub fn default_param(&self) -> Option<Param> {
        Some(match self {
            ParamKind::Float { default, .. } => Param::Float(Track::fixed(*default)),
            ParamKind::Int { default, .. } => Param::Int(*default),
            ParamKind::Bool { default } => Param::Bool(*default),
            ParamKind::Color { default, .. } => Param::Color(Track::fixed(Color::rgba(
                default[0], default[1], default[2], default[3],
            ))),
            ParamKind::Point { default } | ParamKind::Offset { default, .. } => {
                Param::Vec2(Track::fixed(Vec2::new(default[0], default[1])))
            }
            ParamKind::Choice {
                options, default, ..
            } => Param::Choice(options[*default].clone()),
            ParamKind::Vec3 { default } => Param::Vec3(Track::fixed(mz_model::Vec3::new(
                default[0], default[1], default[2],
            ))),
            ParamKind::Orient { .. } => Param::Quat(Track::fixed(mz_model::Quat::IDENTITY)),
            ParamKind::Hue { .. } => Param::Vec2(Track::fixed(Vec2::new(0.0, 0.0))),
            ParamKind::Layer => Param::Layer(None),
            ParamKind::Lut => Param::Media(None),
            ParamKind::Label { .. } => return None,
        })
    }
}

/// The embedded Gold XMLs as `(path, xml)`.
fn am_sources() -> Vec<(String, String)> {
    let Ok(blob) = miniz_oxide::inflate::decompress_to_vec(sources::AM) else {
        return Vec::new();
    };
    let mut out = Vec::new();
    let mut parts = blob.split(|b| *b == 0);
    while let (Some(path), Some(xml)) = (parts.next(), parts.next()) {
        if path.is_empty() {
            break;
        }
        out.push((
            String::from_utf8_lossy(path).into_owned(),
            String::from_utf8_lossy(xml).into_owned(),
        ));
    }
    out
}

/// Every effect, parsed once.
pub struct Registry {
    pub effects: Vec<EffectDef>,
}

impl Registry {
    pub fn get(&self, id: &str) -> Option<&EffectDef> {
        self.effects.iter().find(|e| e.id == id)
    }

    pub fn categories(&self) -> Vec<&str> {
        let mut c: Vec<&str> = self.effects.iter().map(|e| e.category.as_str()).collect();
        c.sort();
        c.dedup();
        c
    }
}

/// The built-in library (manifests that fail to parse are reported by `tests::library_parses`
/// and skipped here, so one bad file cannot take down rendering).
pub fn registry() -> &'static Registry {
    static R: OnceLock<Registry> = OnceLock::new();
    R.get_or_init(|| Registry {
        effects: sources::SOURCES
            .iter()
            .filter_map(|(_, src)| EffectDef::parse(src).ok())
            .chain(
                am_sources()
                    .iter()
                    .filter_map(|(path, xml)| am::parse(xml, path).ok()),
            )
            .collect(),
    })
}

/// Each embedded Gold XML with its parse result (tests and tooling).
pub fn am_parsed() -> Vec<(String, Result<EffectDef, String>)> {
    am_sources()
        .into_iter()
        .map(|(path, xml)| {
            let r = am::parse(&xml, &path);
            (path, r)
        })
        .collect()
}

/// Each embedded manifest with its parse result (tests and tooling).
pub fn sources() -> impl Iterator<Item = (&'static str, Result<EffectDef, DefError>)> {
    sources::SOURCES
        .iter()
        .map(|(path, src)| (*path, EffectDef::parse(src)))
}

/// An instance with every parameter at its default (handy for tests and thumbnails).
pub fn default_instance(def: &EffectDef) -> EffectInstance {
    let mut inst = EffectInstance::new(def.id.clone());
    for p in &def.params {
        if let Some(v) = p.kind.default_param() {
            inst.params.insert(p.name.clone(), v);
        }
    }
    inst
}

#[cfg(test)]
mod tests {
    use super::*;

    const SAMPLE: &str = r#"
id = "test.tint"
name = "Tint"
category = "Colour"

[[param]]
name = "amount"
type = "float"
default = 0.5
min = 0
max = 1

[[param]]
name = "radius"
type = "float"
default = 10
min = 0
max = 100
unit = "px"

[[param]]
name = "mode"
type = "choice"
options = ["soft", "hard"]

[margin]
param = "radius"
scale = 3

[[pass]]
blur = "radius"
save = "blurred"

[[pass]]
input = "src"
buffers = ["blurred"]
glsl = """
vec4 effect(vec2 uv) { return mix(mz_sample(uv), mz_buffer_blurred(uv), p_amount); }
"""
"#;

    #[test]
    fn parses_validates_and_assembles() {
        let d = EffectDef::parse(SAMPLE).unwrap();
        assert_eq!(d.params.len(), 3);
        assert!(matches!(d.passes[0].kind, PassKind::Blur { .. }));
        assert_eq!(d.passes[1].input, Input::Src);
        let fs = d.fragment_source(&d.passes[1]).unwrap();
        assert!(fs.contains("uniform float p_amount;"));
        assert!(fs.contains("uniform int p_mode;"));
        assert!(fs.contains("vec4 mz_buffer_blurred(vec2 uv)"));
        assert!(fs.trim_end().ends_with('}'));
        assert!(d.fragment_source(&d.passes[0]).is_none());
    }

    #[test]
    fn values_scale_px_clamp_and_default() {
        let d = EffectDef::parse(SAMPLE).unwrap();
        let inst = EffectInstance::new("test.tint")
            .with("radius", Param::Float(Track::fixed(40.0)))
            .with("amount", Param::Float(Track::fixed(7.0)))
            .with("mode", Param::Choice("hard".into()));
        let v = d.values(&inst, EvalCtx::new(0.0, 0.0), 0.5);
        assert_eq!(v["radius"], Value::Float(20.0));
        assert_eq!(v["amount"], Value::Float(1.0));
        assert_eq!(v["mode"], Value::Int(1));
        assert_eq!(d.margin_px(&v, 0.5, 100.0), 60.0);
        let defaults = d.values(&default_instance(&d), EvalCtx::new(0.0, 0.0), 1.0);
        assert_eq!(defaults["amount"], Value::Float(0.5));
    }

    #[test]
    fn rejects_bad_manifests() {
        let bad = |from: &str, to: &str| EffectDef::parse(&SAMPLE.replace(from, to)).is_err();
        assert!(bad("default = 0.5", "default = 5.0"));
        assert!(bad("buffers = [\"blurred\"]", "buffers = [\"nope\"]"));
        assert!(bad("blur = \"radius\"", "blur = \"amount\""));
        assert!(bad("vec4 effect(vec2 uv)", "vec4 other(vec2 uv)"));
        assert!(bad("param = \"radius\"", "param = \"amount\""));
    }

    #[test]
    fn gold_kinds_reach_the_shader() {
        let src = r#"
id = "test.gold"
name = "Gold"
category = "Other"

[[param]]
name = "mode"
type = "choice"
options = ["Low", "High"]
default = 1
values = [1, 3]

[[param]]
name = "centre"
type = "offset"
default = [10.0, -5.0]

[[param]]
name = "rot"
type = "vec3"
default = [0.0, 90.0, 0.0]

[[param]]
name = "orient"
type = "orient"

[[param]]
name = "heading"
type = "label"

[[param]]
name = "amount"
type = "float"
default = 0.5
min = 0
max = 1
ui = { display = "percent", step = 0.01, ticks = [0.5] }

[[pass]]
glsl = "vec4 effect(vec2 uv) { return mz_sample(uv); }"
"#;
        let d = EffectDef::parse(src).unwrap();
        let v = d.values(&default_instance(&d), EvalCtx::new(0.0, 0.0), 1.0);
        assert_eq!(v["mode"], Value::Int(3));
        assert_eq!(v["centre"], Value::Vec2([10.0, -5.0]));
        assert_eq!(v["rot"], Value::Vec3([0.0, 90.0, 0.0]));
        let Value::Mat4(m) = v["orient"] else {
            panic!("orient is a matrix")
        };
        assert_eq!(m[0], 1.0);
        assert_eq!(m[5], 1.0);
        assert_eq!(d.param("amount").unwrap().ui.display, Display::Percent);
        let fs = d.fragment_source(&d.passes[0]).unwrap();
        assert!(fs.contains("uniform mat4 p_orient;"));
        assert!(fs.contains("uniform vec3 p_rot;"));
        assert!(!fs.contains("p_heading"));
        assert!(!default_instance(&d).params.contains_key("heading"));
    }

    #[test]
    fn a_quarter_turn_about_z_maps_x_to_y() {
        let h = std::f32::consts::FRAC_1_SQRT_2;
        let m = quat_matrix(
            mz_model::Quat {
                x: 0.0,
                y: 0.0,
                z: h,
                w: h,
            },
            false,
        );
        // Column 0 is where x goes.
        assert!(m[0].abs() < 1e-6 && (m[1] - 1.0).abs() < 1e-6);
        assert_eq!(hue_tint(0.0, 1.0), [1.0, 0.0, 0.0]);
        assert_eq!(hue_tint(120.0, 0.0), [0.0, 0.0, 0.0]);
    }

    #[test]
    fn library_parses() {
        let mut ids = std::collections::BTreeSet::new();
        for (path, def) in sources() {
            let def = def.unwrap_or_else(|e| panic!("{path}: {e}"));
            assert!(ids.insert(def.id.clone()), "duplicate id {}", def.id);
            let category = path.split('/').next().unwrap();
            assert_eq!(
                def.id.split('.').next().unwrap(),
                category,
                "{path}: ids start with their folder"
            );
        }
        let mut failed = Vec::new();
        for (path, def) in am_parsed() {
            match def {
                Ok(def) => assert!(ids.insert(def.id.clone()), "duplicate id {}", def.id),
                Err(e) => failed.push(format!("{path}: {e}")),
            }
        }
        assert!(failed.is_empty(), "{}", failed.join("\n"));
        assert_eq!(registry().effects.len(), ids.len());
    }
}
