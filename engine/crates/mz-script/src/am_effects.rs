//! Gold effect scripts (ADR-0024): each enabled effect with an `animate(env, el, p)` runs once a
//! frame on the element's values and may move, scale, turn or fade it, change its text, or pick
//! which shader groups the renderer runs (kept on the instance as `__groups`).

use mz_effects::{registry, Value};
use mz_model::content::Content;
use mz_model::effect::Param;
use mz_model::{Element, Id, Track, Vec2, Vec3};
use serde_json::{json, Map, Value as Json};

use crate::ScriptHost;

use mz_effects::am::GROUPS;

pub fn has_script(el: &Element) -> bool {
    el.effects.iter().any(|e| {
        e.enabled
            && registry()
                .get(&e.effect)
                .and_then(|d| d.am.as_ref())
                .is_some_and(|a| a.script.is_some())
    })
}

fn param_json(v: &Value) -> Json {
    match *v {
        Value::Float(x) => json!(x),
        Value::Int(x) => json!(x),
        Value::Bool(x) => json!(x),
        Value::Vec2([x, y]) => json!({"x": x, "y": y}),
        Value::Vec3([x, y, z]) => json!({"x": x, "y": y, "z": z}),
        Value::Vec4([r, g, b, a]) => json!({"r": r, "g": g, "b": b, "a": a}),
        Value::Mat4(_) | Value::Layer(_) | Value::Lut(_) => Json::Null,
    }
}

fn num(v: &Json, path: &[&str]) -> Option<f32> {
    let mut v = v;
    for k in path {
        v = v.get(k)?;
    }
    v.as_f64().filter(|x| x.is_finite()).map(|x| x as f32)
}

/// Runs the element's effect scripts at `time_ms`; failures are reported and leave it as it was.
pub fn run(
    host: &mut ScriptHost,
    e: &mut Element,
    time_ms: f64,
    fps: f64,
    errors: &mut Vec<(Id, String)>,
) {
    let ctx = e.ctx_at(time_ms);
    let dur = (e.span.duration().max(1) as f64) / 1000.0;
    let before = e.ctx_at(time_ms - 1000.0 / fps.max(1.0));
    let t = &e.transform;
    let (pos, pos0) = (t.position.sample(ctx), t.position.sample(before));
    let (scale, scale0) = (t.scale.sample(ctx), t.scale.sample(before));
    let (rot, rot0) = (t.rotation.sample(ctx), t.rotation.sample(before));
    let env = json!({
        "time": ctx.p,
        "duration": dur,
        "absTime": time_ms / 1000.0,
        "inTime": e.span.start as f64 / 1000.0,
        "frame": (ctx.seconds * fps).round(),
        "fps": fps,
        "velocity": {"x": pos.x - pos0.x, "y": pos0.y - pos.y},
        "scaleVelocity": scale.x - scale0.x,
        "angularVelocity": rot - rot0,
        "editMode": false,
        "selected": false,
    })
    .to_string();
    for i in 0..e.effects.len() {
        let inst = &e.effects[i];
        if !inst.enabled {
            continue;
        }
        let Some(def) = registry().get(&inst.effect) else {
            continue;
        };
        let Some(src) = def.am.as_ref().and_then(|a| a.script.clone()) else {
            continue;
        };
        let p: Map<String, Json> = def
            .values(inst, ctx, 1.0)
            .iter()
            .map(|(n, v)| (n.clone(), param_json(v)))
            .collect();
        let t = &e.transform;
        let (pos, scale) = (t.position.sample(ctx), t.scale.sample(ctx));
        let text = match &e.content {
            Content::Text(c) => Json::String(c.text.clone()),
            _ => Json::Null,
        };
        let el = json!({
            "transform": {
                "location": {"x": pos.x, "y": pos.y, "z": pos.z},
                "scale": {"x": scale.x, "y": scale.y},
                "angle": t.rotation.sample(ctx),
            },
            "alpha": t.opacity.sample(ctx),
            "text": text,
            "shaderGroups": [0],
        });
        let out = match host.animate(&src, &env, &el.to_string(), &Json::Object(p).to_string()) {
            Ok(s) => s,
            Err(err) => {
                errors.push((e.id, format!("{}: {}", def.name, err.0)));
                continue;
            }
        };
        let Ok(r) = serde_json::from_str::<Json>(&out) else {
            continue;
        };
        let get = |path: &[&str], or: f32| num(&r, path).unwrap_or(or);
        // Only what the script changed is pinned: untouched tracks keep their animation, so
        // the renderer still sees the layer move (motion blur reads that).
        let differs = |a: f32, b: f32| (a - b).abs() > 1e-4;
        let tr = &mut e.transform;
        let p2 = Vec3::new(
            get(&["transform", "location", "x"], pos.x),
            get(&["transform", "location", "y"], pos.y),
            get(&["transform", "location", "z"], pos.z),
        );
        if differs(p2.x, pos.x) || differs(p2.y, pos.y) || differs(p2.z, pos.z) {
            tr.position = Track::fixed(p2);
        }
        let s2 = Vec2::new(
            get(&["transform", "scale", "x"], scale.x),
            get(&["transform", "scale", "y"], scale.y),
        );
        if differs(s2.x, scale.x) || differs(s2.y, scale.y) {
            tr.scale = Track::fixed(s2);
        }
        let angle = tr.rotation.sample(ctx);
        let a2 = get(&["transform", "angle"], angle);
        if differs(a2, angle) {
            tr.rotation = Track::fixed(a2);
        }
        let alpha = tr.opacity.sample(ctx);
        let o2 = get(&["alpha"], alpha).clamp(0.0, 1.0);
        if differs(o2, alpha) {
            tr.opacity = Track::fixed(o2);
        }
        if let (Content::Text(c), Some(s)) = (&mut e.content, r.get("text").and_then(Json::as_str))
        {
            c.text = s.to_owned();
        }
        if let Some(g) = r.get("shaderGroups").and_then(Json::as_array) {
            let groups: Vec<String> = g
                .iter()
                .filter_map(Json::as_i64)
                .map(|x| x.to_string())
                .collect();
            e.effects[i]
                .params
                .insert(GROUPS.into(), Param::Text(groups.join(",")));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::resolve::FrameResolver;
    use crate::Limits;
    use mz_model::content::{Geometry, ShapeContent};
    use mz_model::paint::Fill;
    use mz_model::{Color, Document, Keyframe};
    use mz_time::{FrameRate, Lifespan};
    use std::sync::Arc;

    fn doc_with(effect: &str, moving: bool) -> Document {
        let mut doc = Document::new("x", 100, 100, FrameRate::FPS_30, 2000, 0, "t");
        let mut e = Element::new(
            "dot",
            Lifespan::new(0, 2000),
            Content::Shape(ShapeContent {
                geometry: Geometry::Ellipse {
                    size: Track::fixed(Vec2::new(10.0, 10.0)),
                },
                fill: Fill::solid(Color::WHITE),
            }),
        );
        e.transform.position = if moving {
            Track::keyed(vec![
                Keyframe::new(0.0, Vec3::new(0.0, 50.0, 0.0)),
                Keyframe::new(1.0, Vec3::new(100.0, 50.0, 0.0)),
            ])
        } else {
            Track::fixed(Vec3::new(50.0, 50.0, 0.0))
        };
        let def = registry().get(effect).expect(effect);
        e.effects = vec![mz_effects::default_instance(def)];
        doc.root.elements = vec![Arc::new(e)];
        doc
    }

    fn resolved(doc: &Document, t: f64) -> Element {
        let mut r = FrameResolver::new(Limits::default()).unwrap();
        let out = r.resolve(doc, t);
        assert!(out.errors.is_empty(), "{:?}", out.errors);
        (*out.document.unwrap().root.elements[0]).clone()
    }

    #[test]
    fn jitter_moves_the_layer() {
        let doc = doc_with("com.alightcreative.effects.jitter", false);
        let moved = (0..10)
            .map(|i| {
                resolved(&doc, 100.0 + i as f64 * 70.0)
                    .transform
                    .position
                    .value
            })
            .filter(|p| (p.x - 50.0).abs() > 0.5 || (p.y - 50.0).abs() > 0.5)
            .count();
        assert!(moved >= 5, "{moved}");
    }

    #[test]
    fn blink_hides_the_layer_half_the_time() {
        let doc = doc_with("com.alightcreative.effects.blink", false);
        let hidden = (0..40)
            .filter(|i| resolved(&doc, *i as f64 * 50.0).transform.opacity.value == 0.0)
            .count();
        assert!((10..=30).contains(&hidden), "{hidden}");
    }

    #[test]
    fn motion_blur_picks_its_position_group_only_while_moving() {
        let id = "com.alightcreative.effects.moblurae";
        let moving = resolved(&doc_with(id, true), 500.0);
        let still = resolved(&doc_with(id, false), 500.0);
        let g = |e: &Element| mz_effects::am::groups(&e.effects[0]);
        assert!(g(&moving).contains(&2), "{:?}", g(&moving));
        assert!(g(&still).is_empty(), "{:?}", g(&still));
    }
}
