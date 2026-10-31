//! Effect stacks on elements (spec 13 §6, ADR-0015): adding, ordering and setting parameters,
//! and the views the effect panel shows. Parameter values are document `Param`s; floats,
//! colours and points are tracks and can be keyframed like any other property.

use mz_effects::l10n::tr;
use mz_effects::presets::{presets_for, PresetValue};
use mz_effects::{registry, EffectDef, ParamKind, Unit};
use mz_model::effect::{EffectInstance, Param};
use mz_model::track::Keyframe;
use mz_model::{Color, Element, EvalCtx, Id, Quat, Track, Vec2, Vec3};
use serde::{Deserialize, Serialize};

/// A parameter value from the UI.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", content = "v", rename_all = "camelCase")]
pub enum ParamValue {
    Float(f32),
    Int(i64),
    Bool(bool),
    /// Straight RGBA.
    Color([f32; 4]),
    Point([f32; 2]),
    Vec3([f32; 3]),
    /// A unit quaternion `x, y, z, w`.
    Quat([f32; 4]),
    Choice(String),
    Layer(Option<Id>),
    /// A LUT media item.
    Lut(Option<Id>),
}

fn def_of(id: &str) -> Result<&'static EffectDef, String> {
    registry()
        .get(id)
        .ok_or_else(|| format!("unknown effect {id}"))
}

fn instance_mut(e: &mut Element, fx: Id) -> Result<&mut EffectInstance, String> {
    e.effects
        .iter_mut()
        .find(|i| i.id == fx)
        .ok_or_else(|| "effect not found".to_owned())
}

/// Appends an effect with default parameters; returns the instance id.
pub fn add_effect(e: &mut Element, effect: &str) -> Result<Id, String> {
    def_of(effect)?;
    if !e.content.supports_effects() {
        return Err("this layer cannot have effects".into());
    }
    let inst = EffectInstance::new(effect);
    let id = inst.id;
    e.effects.push(inst);
    Ok(id)
}

pub fn remove_effect(e: &mut Element, fx: Id) -> Result<(), String> {
    let before = e.effects.len();
    e.effects.retain(|i| i.id != fx);
    if e.effects.len() == before {
        return Err("effect not found".into());
    }
    Ok(())
}

pub fn move_effect(e: &mut Element, fx: Id, to: usize) -> Result<(), String> {
    let from = e
        .effects
        .iter()
        .position(|i| i.id == fx)
        .ok_or("effect not found")?;
    let inst = e.effects.remove(from);
    let to = to.min(e.effects.len());
    e.effects.insert(to, inst);
    Ok(())
}

/// A copy of effect `fx` right after it, with the same settings and keyframes.
pub fn duplicate_effect(e: &mut Element, fx: Id) -> Result<Id, String> {
    let at = e
        .effects
        .iter()
        .position(|i| i.id == fx)
        .ok_or("effect not found")?;
    let mut copy = e.effects[at].clone();
    copy.id = Id::new();
    let id = copy.id;
    e.effects.insert(at + 1, copy);
    Ok(id)
}

/// Shows only effect `fx`; when it already is the only one on, turns them all back on.
pub fn solo_effect(e: &mut Element, fx: Id) -> Result<(), String> {
    instance_mut(e, fx)?;
    let alone = e.effects.iter().all(|i| i.enabled == (i.id == fx));
    for i in &mut e.effects {
        i.enabled = alone || i.id == fx;
    }
    Ok(())
}

/// Every setting of effect `fx` back to its default (keyframes and expressions too).
pub fn reset_effect(e: &mut Element, fx: Id) -> Result<(), String> {
    instance_mut(e, fx)?.params.clear();
    Ok(())
}

/// Replaces effect `fx`'s settings with its preset `preset`, keyframes fitted to a layer
/// `layer_ms` long. Settings the preset leaves out go back to their defaults.
pub fn apply_preset(e: &mut Element, fx: Id, preset: &str, layer_ms: i64) -> Result<(), String> {
    let inst = instance_mut(e, fx)?;
    let def = def_of(&inst.effect)?;
    let p = presets_for(&def.id)
        .iter()
        .find(|p| p.id == preset)
        .ok_or_else(|| format!("{} has no preset {preset}", def.id))?;
    inst.params.clear();
    for (name, v) in p.retime(layer_ms) {
        if let Some(pdef) = def.param(&name) {
            if let Some(param) = preset_param(&pdef.kind, &v) {
                inst.params.insert(name, param);
            }
        }
    }
    Ok(())
}

/// A fixed or keyframed track from a preset value; `f` reads one value's numbers.
fn preset_track<T>(v: &PresetValue, f: impl Fn(&[f32]) -> Option<T>) -> Option<Track<T>>
where
    T: mz_model::Interpolate + mz_model::track::Modulate,
{
    if v.keys.is_empty() {
        return f(v.value.as_deref()?).map(Track::fixed);
    }
    let keys = v
        .keys
        .iter()
        .map(|k| Some(Keyframe::new(k.t, f(&k.v)?).eased(k.e.clone().unwrap_or_default())))
        .collect::<Option<Vec<_>>>()?;
    Some(Track::keyed(keys))
}

fn preset_param(kind: &ParamKind, v: &PresetValue) -> Option<Param> {
    // Settings that cannot animate take the preset's (first) value.
    let first = || {
        v.value
            .as_deref()
            .or(v.keys.first().map(|k| k.v.as_slice()))
    };
    let vec2 = |x: &[f32]| (x.len() >= 2).then(|| Vec2::new(x[0], x[1]));
    Some(match kind {
        ParamKind::Float { .. } => Param::Float(preset_track(v, |x| x.first().copied())?),
        ParamKind::Color { .. } => Param::Color(preset_track(v, |x| {
            (x.len() >= 4).then(|| Color::rgba(x[0], x[1], x[2], x[3]))
        })?),
        ParamKind::Point { .. } | ParamKind::Offset { .. } | ParamKind::Hue { .. } => {
            Param::Vec2(preset_track(v, vec2)?)
        }
        ParamKind::Vec3 { .. } => Param::Vec3(preset_track(v, |x| {
            (x.len() >= 3).then(|| Vec3::new(x[0], x[1], x[2]))
        })?),
        ParamKind::Orient { .. } => Param::Quat(preset_track(v, |x| {
            (x.len() >= 4).then(|| {
                Quat {
                    x: x[0],
                    y: x[1],
                    z: x[2],
                    w: x[3],
                }
                .normalized()
            })
        })?),
        ParamKind::Int { .. } => Param::Int(*first()?.first()? as i64),
        ParamKind::Bool { .. } => Param::Bool(*first()?.first()? != 0.0),
        ParamKind::Choice {
            options, values, ..
        } => {
            let want = *first()?.first()? as i32;
            let i = if values.is_empty() {
                usize::try_from(want).ok()?
            } else {
                values.iter().position(|x| *x == want)?
            };
            Param::Choice(options.get(i)?.clone())
        }
        _ => return None,
    })
}

/// Effects `fx` of the element (all of them when empty), as JSON to paste elsewhere.
pub fn copy_effects(e: &Element, fx: &[Id]) -> String {
    let picked: Vec<&EffectInstance> = e
        .effects
        .iter()
        .filter(|i| fx.is_empty() || fx.contains(&i.id))
        .collect();
    serde_json::to_string(&picked).unwrap_or_else(|_| "[]".into())
}

/// Adds copied effects (from [`copy_effects`]) to the end of the element's stack, as new
/// instances. Effects this engine does not know are skipped.
pub fn paste_effects(e: &mut Element, json: &str) -> Result<Vec<Id>, String> {
    if !e.content.supports_effects() {
        return Err("this layer cannot have effects".into());
    }
    let list: Vec<EffectInstance> =
        serde_json::from_str(json).map_err(|err| format!("not copied effects: {err}"))?;
    let mut ids = Vec::new();
    for mut inst in list {
        if def_of(&inst.effect).is_err() {
            continue;
        }
        inst.id = Id::new();
        ids.push(inst.id);
        e.effects.push(inst);
    }
    Ok(ids)
}

pub fn set_effect_enabled(e: &mut Element, fx: Id, on: bool) -> Result<(), String> {
    instance_mut(e, fx)?.enabled = on;
    Ok(())
}

/// The track a keyframeable parameter lives in, created from the definition's default.
fn track_param<'a>(inst: &'a mut EffectInstance, name: &str, kind: &ParamKind) -> &'a mut Param {
    inst.params
        .entry(name.to_owned())
        .or_insert_with(|| kind.default_param().unwrap_or(Param::Bool(false)))
}

fn set_track<T: mz_model::Interpolate + mz_model::track::Modulate>(
    t: &mut Track<T>,
    p: f64,
    tol: f64,
    v: T,
    animate: bool,
) {
    if animate && t.keys().is_empty() {
        t.add_key(p, tol);
    }
    t.set_at(p, tol, v);
}

/// Sets a parameter at lifespan fraction `p` (`tol` is half a frame). With `animate`, a
/// keyframe is written for keyframeable kinds.
/// Sets (or with `None` removes) the expression driving a keyframeable parameter.
pub fn set_effect_expression(
    e: &mut Element,
    fx: Id,
    name: &str,
    source: Option<String>,
) -> Result<(), String> {
    let inst = instance_mut(e, fx)?;
    let def = def_of(&inst.effect)?;
    let pdef = def
        .param(name)
        .ok_or_else(|| format!("{} has no parameter {name}", def.id))?;
    let mut done = false;
    mz_model::visit::param_tracks(track_param(inst, name, &pdef.kind), &mut |t| {
        t.set_expression(source.clone());
        done = true;
    });
    if done {
        Ok(())
    } else {
        Err(format!("{name} cannot take an expression"))
    }
}

/// A parameter's expression, if it has one.
pub fn effect_expression(e: &Element, fx: Id, name: &str) -> Option<String> {
    let inst = e.effects.iter().find(|f| f.id == fx)?;
    let mut p = inst.params.get(name)?.clone();
    let mut out = None;
    mz_model::visit::param_tracks(&mut p, &mut |t| out = t.expression().map(str::to_owned));
    out
}

pub fn set_effect_param(
    e: &mut Element,
    fx: Id,
    name: &str,
    value: &ParamValue,
    p: f64,
    tol: f64,
    animate: bool,
) -> Result<(), String> {
    let inst = instance_mut(e, fx)?;
    let def = def_of(&inst.effect)?;
    let pdef = def
        .param(name)
        .ok_or_else(|| format!("{} has no parameter {name}", def.id))?;
    let bad = || format!("{name} does not take {value:?}");
    match (&pdef.kind, value) {
        (ParamKind::Float { min, max, .. }, ParamValue::Float(v)) => {
            if let Param::Float(t) = track_param(inst, name, &pdef.kind) {
                set_track(t, p, tol, v.clamp(*min, *max), animate);
            }
        }
        (ParamKind::Color { .. }, ParamValue::Color(c)) => {
            if let Param::Color(t) = track_param(inst, name, &pdef.kind) {
                set_track(t, p, tol, Color::rgba(c[0], c[1], c[2], c[3]), animate);
            }
        }
        (
            ParamKind::Point { .. } | ParamKind::Offset { .. } | ParamKind::Hue { .. },
            ParamValue::Point(v),
        ) => {
            if let Param::Vec2(t) = track_param(inst, name, &pdef.kind) {
                set_track(t, p, tol, Vec2::new(v[0], v[1]), animate);
            }
        }
        (ParamKind::Vec3 { .. }, ParamValue::Vec3(v)) => {
            if let Param::Vec3(t) = track_param(inst, name, &pdef.kind) {
                set_track(t, p, tol, Vec3::new(v[0], v[1], v[2]), animate);
            }
        }
        (ParamKind::Orient { .. }, ParamValue::Quat(q)) => {
            if let Param::Quat(t) = track_param(inst, name, &pdef.kind) {
                set_track(
                    t,
                    p,
                    tol,
                    Quat {
                        x: q[0],
                        y: q[1],
                        z: q[2],
                        w: q[3],
                    }
                    .normalized(),
                    animate,
                );
            }
        }
        (ParamKind::Int { min, max, .. }, ParamValue::Int(v)) => {
            inst.params
                .insert(name.into(), Param::Int((*v).clamp(*min, *max)));
        }
        (ParamKind::Bool { .. }, ParamValue::Bool(v)) => {
            inst.params.insert(name.into(), Param::Bool(*v));
        }
        (ParamKind::Choice { options, .. }, ParamValue::Choice(c)) => {
            if !options.contains(c) {
                return Err(format!("{c} is not an option of {name}"));
            }
            inst.params.insert(name.into(), Param::Choice(c.clone()));
        }
        (ParamKind::Layer, ParamValue::Layer(id)) => {
            inst.params.insert(name.into(), Param::Layer(*id));
        }
        (ParamKind::Lut, ParamValue::Lut(id)) => {
            inst.params.insert(name.into(), Param::Media(*id));
        }
        _ => return Err(bad()),
    }
    Ok(())
}

/// A parameter of an effect on the layer, as stored (absent until it is first changed).
pub fn effect_param_mut<'a>(
    e: &'a mut Element,
    fx: Id,
    name: &str,
) -> Result<&'a mut Param, String> {
    instance_mut(e, fx)?
        .params
        .get_mut(name)
        .ok_or_else(|| format!("{name} has no keyframes"))
}

/// Adds or removes a keyframe on a keyframeable parameter at `p`.
pub fn effect_keyframe(
    e: &mut Element,
    fx: Id,
    name: &str,
    p: f64,
    tol: f64,
    add: bool,
) -> Result<(), String> {
    let inst = instance_mut(e, fx)?;
    let def = def_of(&inst.effect)?;
    let pdef = def
        .param(name)
        .ok_or_else(|| format!("no parameter {name}"))?;
    match track_param(inst, name, &pdef.kind) {
        Param::Float(t) if add => t.add_key(p, tol),
        Param::Color(t) if add => t.add_key(p, tol),
        Param::Vec2(t) if add => t.add_key(p, tol),
        Param::Float(t) => {
            t.remove_key(p, tol);
        }
        Param::Color(t) => {
            t.remove_key(p, tol);
        }
        Param::Vec2(t) => {
            t.remove_key(p, tol);
        }
        _ => return Err(format!("{name} cannot be keyframed")),
    }
    Ok(())
}

/// One parameter for the effect panel: its definition and value at a time.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ParamView {
    pub name: String,
    pub label: String,
    pub kind: &'static str,
    pub value: ParamValue,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub min: Option<f64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub max: Option<f64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub unit: Option<&'static str>,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub options: Vec<String>,
    /// The options as shown, in the app's language (empty when they read as `options`).
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub option_labels: Vec<String>,
    /// Gold slider hints: step, how the number reads (`percent`, `angle`, `kelvin`…) and marks.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub step: Option<f32>,
    #[serde(skip_serializing_if = "str::is_empty")]
    pub display: &'static str,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub ticks: Vec<f32>,
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub logscale: bool,
    /// Kept for the shader but not shown, or shown only while another parameter allows it.
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub hidden: bool,
    /// Parameters this switch (while on) or each choice option shows.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub targets: Vec<Vec<String>>,
    pub keyframeable: bool,
    pub keyed_here: bool,
    pub animated: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub expression: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct EffectView {
    pub id: Id,
    pub effect: String,
    pub name: String,
    pub category: String,
    pub enabled: bool,
    /// The definition is missing (made by a newer version); kept, not rendered.
    pub unknown: bool,
    pub params: Vec<ParamView>,
    /// Ready-made settings, applied with [`apply_preset`].
    pub presets: Vec<PresetView>,
}

/// One preset on the effect panel's chip row.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct PresetView {
    pub id: String,
    pub label: String,
}

/// The effect stack of `e` at `ctx` (`tol` is half a frame in lifespan fraction).
pub fn effects_view(e: &Element, ctx: EvalCtx, tol: f64) -> Vec<EffectView> {
    e.effects
        .iter()
        .map(|inst| match registry().get(&inst.effect) {
            None => EffectView {
                id: inst.id,
                effect: inst.effect.clone(),
                name: inst.effect.clone(),
                category: String::new(),
                enabled: inst.enabled,
                unknown: true,
                params: Vec::new(),
                presets: Vec::new(),
            },
            Some(def) => EffectView {
                id: inst.id,
                effect: def.id.clone(),
                name: tr(&def.name),
                category: def.category.clone(),
                enabled: inst.enabled,
                unknown: false,
                params: def
                    .params
                    .iter()
                    .map(|p| param_view(def, inst, p, ctx, tol))
                    .collect(),
                presets: presets_for(&def.id)
                    .iter()
                    .map(|p| PresetView {
                        id: p.id.clone(),
                        label: tr(&p.label),
                    })
                    .collect(),
            },
        })
        .collect()
}

fn param_view(
    _def: &EffectDef,
    inst: &EffectInstance,
    p: &mz_effects::ParamDef,
    ctx: EvalCtx,
    tol: f64,
) -> ParamView {
    let stored = inst.params.get(&p.name);
    let (keyed_here, animated) = match stored {
        Some(Param::Float(t)) => (t.key_near(ctx.p, tol).is_some(), t.is_animated()),
        Some(Param::Color(t)) => (t.key_near(ctx.p, tol).is_some(), t.is_animated()),
        Some(Param::Vec2(t)) => (t.key_near(ctx.p, tol).is_some(), t.is_animated()),
        Some(Param::Vec3(t)) => (t.key_near(ctx.p, tol).is_some(), t.is_animated()),
        Some(Param::Quat(t)) => (t.key_near(ctx.p, tol).is_some(), t.is_animated()),
        _ => (false, false),
    };
    let mut v = ParamView {
        name: p.name.clone(),
        label: if p.label.is_empty() {
            p.name.clone()
        } else {
            tr(&p.label)
        },
        kind: "",
        value: ParamValue::Bool(false),
        min: None,
        max: None,
        unit: None,
        options: Vec::new(),
        option_labels: Vec::new(),
        step: p.ui.step,
        display: display_name(p.ui.display),
        ticks: p.ui.ticks.clone(),
        logscale: p.ui.logscale,
        hidden: p.ui.hidden,
        targets: if p.ui.targets.is_empty() {
            Vec::new()
        } else {
            vec![p.ui.targets.clone()]
        },
        keyframeable: false,
        keyed_here,
        animated,
        expression: stored.and_then(|p| {
            let mut p = p.clone();
            let mut out = None;
            mz_model::visit::param_tracks(&mut p, &mut |t| out = t.expression().map(str::to_owned));
            out
        }),
    };
    match &p.kind {
        ParamKind::Float {
            default,
            min,
            max,
            unit,
        } => {
            v.kind = "float";
            v.keyframeable = true;
            v.min = Some(*min as f64);
            v.max = Some(*max as f64);
            v.unit = match unit {
                Unit::None => None,
                Unit::Px => Some("px"),
                Unit::Deg => Some("deg"),
            };
            v.value = ParamValue::Float(match stored {
                Some(Param::Float(t)) => t.sample(ctx),
                _ => *default,
            });
        }
        ParamKind::Int { default, min, max } => {
            v.kind = "int";
            v.min = Some(*min as f64);
            v.max = Some(*max as f64);
            v.value = ParamValue::Int(match stored {
                Some(Param::Int(i)) => *i,
                _ => *default,
            });
        }
        ParamKind::Bool { default } => {
            v.kind = "bool";
            v.value = ParamValue::Bool(match stored {
                Some(Param::Bool(b)) => *b,
                _ => *default,
            });
        }
        ParamKind::Color { default, .. } => {
            v.kind = "color";
            v.keyframeable = true;
            v.value = ParamValue::Color(match stored {
                Some(Param::Color(t)) => {
                    let c = t.sample(ctx);
                    [c.r, c.g, c.b, c.a]
                }
                _ => *default,
            });
        }
        ParamKind::Point { default } => {
            v.kind = "point";
            v.keyframeable = true;
            v.value = ParamValue::Point(match stored {
                Some(Param::Vec2(t)) => {
                    let p = t.sample(ctx);
                    [p.x, p.y]
                }
                _ => *default,
            });
        }
        ParamKind::Offset { default, min, max } => {
            v.kind = "offset";
            v.keyframeable = true;
            v.min = min.map(|m| m[0].min(m[1]) as f64);
            v.max = max.map(|m| m[0].max(m[1]) as f64);
            v.value = ParamValue::Point(match stored {
                Some(Param::Vec2(t)) => {
                    let p = t.sample(ctx);
                    [p.x, p.y]
                }
                _ => *default,
            });
        }
        ParamKind::Vec3 { default } => {
            v.kind = "vec3";
            v.keyframeable = true;
            v.value = ParamValue::Vec3(match stored {
                Some(Param::Vec3(t)) => {
                    let p = t.sample(ctx);
                    [p.x, p.y, p.z]
                }
                _ => *default,
            });
        }
        ParamKind::Orient { .. } => {
            v.kind = "orient";
            v.keyframeable = true;
            let q = match stored {
                Some(Param::Quat(t)) => t.sample(ctx),
                _ => Quat::IDENTITY,
            };
            v.value = ParamValue::Quat([q.x, q.y, q.z, q.w]);
        }
        ParamKind::Hue { .. } => {
            v.kind = "hue";
            v.keyframeable = true;
            v.value = ParamValue::Point(match stored {
                Some(Param::Vec2(t)) => {
                    let p = t.sample(ctx);
                    [p.x, p.y]
                }
                _ => [0.0, 0.0],
            });
        }
        ParamKind::Label { tip } => {
            v.kind = if *tip { "tip" } else { "section" };
        }
        ParamKind::Choice {
            options,
            default,
            targets,
            ..
        } => {
            v.kind = "choice";
            v.options = options.clone();
            let shown: Vec<String> = options.iter().map(|o| tr(o)).collect();
            if shown != *options {
                v.option_labels = shown;
            }
            if !targets.is_empty() {
                v.targets = targets.clone();
            }
            v.value = ParamValue::Choice(match stored {
                Some(Param::Choice(c)) => c.clone(),
                _ => options[*default].clone(),
            });
        }
        ParamKind::Layer => {
            v.kind = "layer";
            v.value = ParamValue::Layer(match stored {
                Some(Param::Layer(id)) => *id,
                _ => None,
            });
        }
        ParamKind::Lut => {
            v.kind = "lut";
            v.value = ParamValue::Lut(match stored {
                Some(Param::Media(id)) => *id,
                _ => None,
            });
        }
    }
    v
}

/// The effect library for the browser: id, name and category per effect.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct LibraryEntry {
    pub id: String,
    /// In the app's language.
    pub name: String,
    /// The English name when `name` is a translation (search matches both).
    #[serde(skip_serializing_if = "String::is_empty")]
    pub english: String,
    pub category: String,
    #[serde(skip_serializing_if = "String::is_empty")]
    pub description: String,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub tags: Vec<String>,
    /// GPU passes a frame takes (more means slower on low-end phones).
    pub passes: u32,
    /// `light`, `medium` or `heavy`, from the measured cost (heavy ones get a badge and play
    /// back at a lower preview resolution on weak phones).
    pub cost: &'static str,
    /// Works on text layers only.
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub text: bool,
}

/// Every effect the browser offers (internal and deprecated ones stay out; old projects that
/// use them still render).
pub fn library() -> Vec<LibraryEntry> {
    let mut v: Vec<LibraryEntry> = registry()
        .effects
        .iter()
        .filter(|d| !d.hidden)
        .map(|d| {
            let am = d.am.as_deref();
            let passes = match am {
                Some(a) => {
                    let iterations = if a.iterations.is_some() { 4 } else { 1 };
                    (a.passes.len().max(1) * iterations) as u32
                }
                None => d.passes.len() as u32,
            };
            let name = tr(&d.name);
            LibraryEntry {
                id: d.id.clone(),
                english: if name == d.name {
                    String::new()
                } else {
                    d.name.clone()
                },
                name,
                category: d.category.clone(),
                description: tr(&d.description),
                tags: d.tags.clone(),
                passes,
                cost: mz_effects::cost::tier(&d.id).name(),
                text: am.is_some_and(|a| a.kind == "text"),
            }
        })
        .collect();
    v.sort_by(|a, b| (&a.category, &a.name).cmp(&(&b.category, &b.name)));
    v
}

fn display_name(d: mz_effects::Display) -> &'static str {
    use mz_effects::Display as D;
    match d {
        D::Number => "",
        D::Integer => "integer",
        D::Percent => "percent",
        D::RelativePercent => "relative-percent",
        D::Angle => "angle",
        D::AngleRange => "angle-range",
        D::Seconds => "seconds",
        D::Frames => "frames",
        D::Hz => "hz",
        D::Rpm => "rpm",
        D::Kelvin => "kelvin",
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::content::{Content, Geometry, ShapeContent};
    use mz_model::paint::Fill;
    use mz_time::Lifespan;

    fn el() -> Element {
        Element::new(
            "e",
            Lifespan::new(0, 1000),
            Content::Shape(ShapeContent {
                geometry: Geometry::Ellipse {
                    size: Track::fixed(Vec2::new(10.0, 10.0)),
                },
                fill: Fill::solid(Color::WHITE),
            }),
        )
    }

    #[test]
    fn every_gold_preset_applies_and_keeps_its_settings() {
        let (mut total, mut landed) = (0, 0);
        for list in mz_effects::presets::presets().values() {
            for p in list {
                let mut e = el();
                let fx = add_effect(&mut e, &p.effect).unwrap();
                apply_preset(&mut e, fx, &p.id, 3000).unwrap();
                total += p.params.len();
                landed += e.effects[0].params.len();
            }
        }
        // A few preset settings belong to older versions of their effect and are dropped.
        assert!(
            landed * 100 >= total * 95,
            "{landed} of {total} settings kept"
        );
    }

    #[test]
    fn duplicates_solos_resets_copies_and_pastes() {
        let mut e = el();
        let a = add_effect(&mut e, "blur.gaussian").unwrap();
        let b = add_effect(&mut e, "color.invert").unwrap();
        set_effect_param(
            &mut e,
            a,
            "radius",
            &ParamValue::Float(30.0),
            0.0,
            0.01,
            false,
        )
        .unwrap();
        let c = duplicate_effect(&mut e, a).unwrap();
        assert_eq!(
            e.effects.iter().map(|i| i.id).collect::<Vec<_>>(),
            [a, c, b]
        );
        assert_eq!(e.effects[1].params, e.effects[0].params);
        solo_effect(&mut e, b).unwrap();
        assert_eq!(
            e.effects.iter().map(|i| i.enabled).collect::<Vec<_>>(),
            [false, false, true]
        );
        solo_effect(&mut e, b).unwrap();
        assert!(
            e.effects.iter().all(|i| i.enabled),
            "solo again turns all back on"
        );
        reset_effect(&mut e, c).unwrap();
        assert!(e.effects[1].params.is_empty());
        let json = copy_effects(&e, &[a]);
        let mut other = el();
        let pasted = paste_effects(&mut other, &json).unwrap();
        assert_eq!(pasted.len(), 1);
        assert_ne!(pasted[0], a, "pasted effects are new instances");
        assert_eq!(other.effects[0].params, e.effects[0].params);
        assert!(paste_effects(&mut other, "nonsense").is_err());
    }

    #[test]
    fn adds_orders_and_toggles_effects() {
        let mut e = el();
        let a = add_effect(&mut e, "blur.gaussian").unwrap();
        let b = add_effect(&mut e, "color.invert").unwrap();
        assert!(add_effect(&mut e, "nope").is_err());
        move_effect(&mut e, b, 0).unwrap();
        assert_eq!(e.effects[0].id, b);
        set_effect_enabled(&mut e, a, false).unwrap();
        assert!(!e.effects[1].enabled);
        remove_effect(&mut e, b).unwrap();
        assert_eq!(e.effects.len(), 1);
        assert!(remove_effect(&mut e, b).is_err());
        let lib = library();
        assert!(lib.len() >= 60);
        assert!(lib
            .windows(2)
            .all(|w| (&w[0].category, &w[0].name) <= (&w[1].category, &w[1].name)));
    }

    #[test]
    fn sets_keyframes_and_views_parameters() {
        let mut e = el();
        let fx = add_effect(&mut e, "blur.gaussian").unwrap();
        set_effect_param(
            &mut e,
            fx,
            "radius",
            &ParamValue::Float(4.0),
            0.0,
            0.01,
            true,
        )
        .unwrap();
        set_effect_param(
            &mut e,
            fx,
            "radius",
            &ParamValue::Float(40.0),
            1.0,
            0.01,
            true,
        )
        .unwrap();
        // Clamped to the definition's range.
        set_effect_param(
            &mut e,
            fx,
            "radius",
            &ParamValue::Float(1e6),
            1.0,
            0.01,
            false,
        )
        .unwrap();
        let v = effects_view(&e, EvalCtx::new(0.5, 0.5), 0.01);
        let r = &v[0].params[0];
        assert_eq!((r.kind, r.unit), ("float", Some("px")));
        assert!(r.animated && !r.keyed_here);
        let ParamValue::Float(mid) = r.value else {
            panic!()
        };
        assert!(mid > 50.0 && mid < 150.0, "{mid}");
        assert!(set_effect_param(
            &mut e,
            fx,
            "radius",
            &ParamValue::Bool(true),
            0.0,
            0.01,
            false
        )
        .is_err());
        assert!(set_effect_param(
            &mut e,
            fx,
            "nope",
            &ParamValue::Float(1.0),
            0.0,
            0.01,
            false
        )
        .is_err());
        effect_keyframe(&mut e, fx, "radius", 0.0, 0.01, false).unwrap();
        let wave = add_effect(&mut e, "distort.wave").unwrap();
        set_effect_param(
            &mut e,
            wave,
            "direction",
            &ParamValue::Choice("vertical".into()),
            0.0,
            0.01,
            false,
        )
        .unwrap();
        assert!(set_effect_param(
            &mut e,
            wave,
            "direction",
            &ParamValue::Choice("diagonal".into()),
            0.0,
            0.01,
            false
        )
        .is_err());
        assert!(effect_keyframe(&mut e, wave, "direction", 0.0, 0.01, true).is_err());
        let json = serde_json::to_string(&effects_view(&e, EvalCtx::new(0.0, 0.0), 0.01)).unwrap();
        assert!(
            json.contains("\"options\":[\"horizontal\",\"vertical\"]"),
            "{json}"
        );
        let back: ParamValue = serde_json::from_str(r#"{"type":"point","v":[0.2,0.8]}"#).unwrap();
        assert_eq!(back, ParamValue::Point([0.2, 0.8]));
    }
}
