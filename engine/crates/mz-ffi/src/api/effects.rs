//! Effects from Dart: the library, a layer's effect stack (JSON views), edits, blend modes,
//! clipping, adjustment layers, and engine-rendered thumbnails for the effect browser.

use std::cell::RefCell;
use std::sync::Arc;

use anyhow::{anyhow, Result};
use mz_model::content::{Content, MediaContent, TextAlign, TextContent, TextStyle};
use mz_model::paint::{BlendMode, Fill, Fit};
use mz_model::{ClipTiming, Color, Document, Element, Id, Track, Vec2, Vec3};
use mz_project::effects::{effects_view, library, ParamValue};
use mz_render::{ImageProvider, RenderRequest, Renderer};
use mz_time::{FrameRate, Lifespan};

use super::project::{edited, id, with_session, KeyframeEasing, ProjectView};

/// The effect library as JSON: `[{id, name, category}]`, sorted by category and name.
#[flutter_rust_bridge::frb(sync)]
pub fn effects_library() -> String {
    serde_json::to_string(&library()).unwrap_or_else(|_| "[]".into())
}

/// A layer's effect stack at `at_ms` as JSON (parameters with values, ranges and keyframes).
#[flutter_rust_bridge::frb(sync)]
pub fn project_element_effects(element_id: String, at_ms: i64) -> Result<String> {
    let e = id(&element_id)?;
    with_session(|s, _| {
        let doc = s.document();
        let (_, el) = doc
            .root
            .find_deep(e)
            .ok_or_else(|| anyhow!("element not found"))?;
        let tol = (500.0 / doc.root.frame_rate.as_f64()) / el.span.duration().max(1) as f64;
        let v = effects_view(el, el.ctx_at(at_ms as f64), tol);
        Ok(serde_json::to_string(&v)?)
    })
}

pub fn edit_add_effect(element_id: String, effect_id: String) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| s.add_effect(e, &effect_id).map(|_| ()).map_err(Into::into))
}

pub fn edit_remove_effect(element_id: String, effect_instance: String) -> Result<ProjectView> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    edited(|s| Ok(s.remove_effect(e, fx)?))
}

pub fn edit_duplicate_effect(element_id: String, effect_instance: String) -> Result<ProjectView> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    edited(|s| s.duplicate_effect(e, fx).map(|_| ()).map_err(Into::into))
}

/// Shows only this effect of the layer (again: all of them).
pub fn edit_solo_effect(element_id: String, effect_instance: String) -> Result<ProjectView> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    edited(|s| Ok(s.solo_effect(e, fx)?))
}

/// Every setting of the effect back to its default.
pub fn edit_reset_effect(element_id: String, effect_instance: String) -> Result<ProjectView> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    edited(|s| Ok(s.reset_effect(e, fx)?))
}

/// The layer's effects `effect_instances` (all when empty) as JSON for
/// [`edit_paste_effects`].
#[flutter_rust_bridge::frb(sync)]
pub fn project_copy_effects(element_id: String, effect_instances: Vec<String>) -> Result<String> {
    let e = id(&element_id)?;
    let fx = effect_instances
        .iter()
        .map(|x| id(x))
        .collect::<Result<Vec<_>>>()?;
    with_session(|s, _| {
        let doc = s.document();
        let (_, el) = doc
            .root
            .find_deep(e)
            .ok_or_else(|| anyhow!("element not found"))?;
        Ok(mz_project::effects::copy_effects(el, &fx))
    })
}

/// Adds copied effects to each of the layers.
pub fn edit_paste_effects(element_ids: Vec<String>, effects_json: String) -> Result<ProjectView> {
    let ids = element_ids
        .iter()
        .map(|x| id(x))
        .collect::<Result<Vec<_>>>()?;
    edited(|s| Ok(s.paste_effects(&ids, &effects_json)?))
}

pub fn edit_move_effect(
    element_id: String,
    effect_instance: String,
    to: u32,
) -> Result<ProjectView> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    edited(|s| Ok(s.move_effect(e, fx, to as usize)?))
}

pub fn edit_set_effect_enabled(
    element_id: String,
    effect_instance: String,
    enabled: bool,
) -> Result<ProjectView> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    edited(|s| Ok(s.set_effect_enabled(e, fx, enabled)?))
}

/// Sets a parameter: `value_json` is `{"type": "float"|"int"|"bool"|"color"|"point"|"choice"|
/// "layer", "v": ...}`.
pub fn edit_set_effect_param(
    element_id: String,
    effect_instance: String,
    name: String,
    value_json: String,
    at_ms: i64,
    animate: bool,
    gesture: bool,
) -> Result<ProjectView> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    let v: ParamValue =
        serde_json::from_str(&value_json).map_err(|err| anyhow!("bad value: {err}"))?;
    edited(|s| Ok(s.set_effect_param(e, fx, &name, &v, at_ms, animate, gesture)?))
}

pub fn edit_effect_keyframe(
    element_id: String,
    effect_instance: String,
    name: String,
    at_ms: i64,
    add: bool,
) -> Result<ProjectView> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    edited(|s| Ok(s.effect_keyframe(e, fx, &name, at_ms, add)?))
}

/// The language effect names, settings and presets are shown in (the app's locale, such as
/// `es` or `pt-BR`; English when the engine has no translations for it).
#[flutter_rust_bridge::frb(sync)]
pub fn set_effect_language(lang: String) {
    mz_effects::l10n::set_language(&lang);
}

/// Replaces an effect's settings with one of its presets (the `presets` of its view).
pub fn edit_apply_effect_preset(
    element_id: String,
    effect_instance: String,
    preset: String,
) -> Result<ProjectView> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    edited(|s| Ok(s.apply_effect_preset(e, fx, &preset)?))
}

/// The keyframes of an effect parameter with the easing into each, like `edit_keyframes`.
#[flutter_rust_bridge::frb(sync)]
pub fn edit_effect_keyframes(
    element_id: String,
    effect_instance: String,
    name: String,
) -> Result<Vec<KeyframeEasing>> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    with_session(|s, _| {
        s.effect_keyframes(e, fx, &name)?
            .into_iter()
            .map(|(at_ms, easing)| {
                Ok(KeyframeEasing {
                    at_ms,
                    easing_json: serde_json::to_string(&easing)?,
                })
            })
            .collect()
    })
}

/// Sets the easing into an effect parameter's keyframe at `at_ms`, like `edit_set_easing`.
pub fn edit_set_effect_easing(
    element_id: String,
    effect_instance: String,
    name: String,
    at_ms: i64,
    easing_json: String,
    all: bool,
    gesture: bool,
) -> Result<ProjectView> {
    let (e, fx) = (id(&element_id)?, id(&effect_instance)?);
    let easing: mz_model::Easing = serde_json::from_str(&easing_json)?;
    edited(|s| Ok(s.set_effect_easing(e, fx, &name, at_ms, easing, all, gesture)?))
}

/// `mode` is a blend mode name as the document stores it (`normal`, `multiply`, `softLight`, …).
pub fn edit_set_blend(element_id: String, mode: String) -> Result<ProjectView> {
    let e = id(&element_id)?;
    let b: BlendMode = serde_json::from_value(serde_json::Value::String(mode.clone()))
        .map_err(|_| anyhow!("unknown blend mode {mode}"))?;
    edited(|s| Ok(s.set_blend(e, b)?))
}

pub fn edit_set_clip(element_id: String, clip: bool) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| Ok(s.set_clip_to_below(e, clip)?))
}

/// Imports a `.cube` LUT into the open project; returns its media id for the LUT parameter.
pub fn edit_import_lut(path: String, name: String) -> Result<String> {
    with_session(|s, cache| {
        let m = s.import_lut(std::path::Path::new(&path), &name)?;
        super::project::push_preview(s, cache);
        Ok(m.to_string())
    })
}

pub fn edit_add_adjustment(at_ms: i64) -> Result<ProjectView> {
    edited(|s| s.add_adjustment(at_ms).map(|_| ()).map_err(Into::into))
}

/// A colourful still the thumbnails show effects on.
struct Sample;

impl ImageProvider for Sample {
    fn image(&mut self, _media: Id) -> Option<(u32, u32, Vec<u8>)> {
        let (w, h) = (96u32, 64u32);
        let mut px = Vec::with_capacity((w * h * 4) as usize);
        for y in 0..h {
            for x in 0..w {
                let (fx, fy) = (x as f32 / (w - 1) as f32, y as f32 / (h - 1) as f32);
                let check = ((x / 8 + y / 8) % 2) as f32 * 0.25;
                px.extend_from_slice(&[
                    (255.0 * fx) as u8,
                    (255.0 * (1.0 - fy) * 0.8 + 40.0 * check) as u8,
                    (255.0 * (0.3 + 0.7 * fy * (1.0 - fx)) - 50.0 * check).max(0.0) as u8,
                    255,
                ]);
            }
        }
        Some((w, h, px))
    }
}

fn sample_document(effect: &str) -> Document {
    let mut doc = Document::new("thumb", 320, 180, FrameRate::FPS_30, 2000, 0, "thumbnail");
    doc.root.background = Color::rgba(0.1, 0.1, 0.12, 1.0);
    let mut photo = Element::new(
        "photo",
        Lifespan::new(0, 2000),
        Content::Media(MediaContent {
            media: Id::from_u128(1),
            size: Vec2::new(220.0, 148.0),
            fit: Fit::Fill,
            timing: ClipTiming::default(),
            volume: Track::fixed(1.0),
            muted: true,
        }),
    );
    photo.transform.position = Track::fixed(Vec3::new(160.0, 90.0, 0.0));
    if let Some(def) = mz_effects::registry().get(effect) {
        photo.effects = vec![mz_effects::default_instance(def)];
    }
    let mut style = TextStyle {
        size: Track::fixed(30.0),
        align: TextAlign::Center,
        ..Default::default()
    };
    style.font.weight = 800;
    let mut text = Element::new(
        "label",
        Lifespan::new(0, 2000),
        Content::Text(TextContent {
            text: "Aa".into(),
            style,
            fill: Fill::solid(Color::WHITE),
            animators: Vec::new(),
        }),
    );
    text.transform.position = Track::fixed(Vec3::new(160.0, 90.0, 0.0));
    doc.root.elements = vec![Arc::new(photo), Arc::new(text)];
    doc
}

thread_local! {
    /// A headless GPU per worker thread, kept for the next thumbnail.
    static THUMBS: RefCell<Option<(mz_gpu::egl::EglContext, Renderer)>> = const { RefCell::new(None) };
}

/// A thumbnail of `effect_id` at default settings: top-down RGBA8, `width`×`height`.
pub fn effect_thumbnail(effect_id: String, width: u32, height: u32) -> Result<Vec<u8>> {
    if mz_effects::registry().get(&effect_id).is_none() {
        return Err(anyhow!("unknown effect {effect_id}"));
    }
    THUMBS.with(|cell| {
        let mut slot = cell.borrow_mut();
        if slot.is_none() {
            let ctx = mz_gpu::egl::EglContext::new(mz_gpu::egl::Target::Headless)
                .map_err(|e| anyhow!("{e}"))?;
            let gpu = unsafe { mz_gpu::Gpu::new(|n| ctx.get_proc_address(n)) }
                .map_err(|e| anyhow!("{e}"))?;
            *slot = Some((ctx, Renderer::new(gpu)));
        }
        let (ctx, r) = slot.as_mut().unwrap();
        ctx.make_current().map_err(|e| anyhow!("{e}"))?;
        let doc = sample_document(&effect_id);
        let req = RenderRequest {
            document: &doc,
            scene: &doc.root,
            time: 500.0,
            output: (width.clamp(16, 1024), height.clamp(16, 1024)),
        };
        r.render_to_rgba8(&req, &mut Sample)
            .map_err(|e| anyhow!("{e}"))
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn library_and_thumbnails() {
        let lib: serde_json::Value = serde_json::from_str(&effects_library()).unwrap();
        assert!(lib.as_array().unwrap().len() >= 60);
        let plain = effect_thumbnail("color.invert".into(), 64, 36).unwrap();
        assert_eq!(plain.len(), 64 * 36 * 4);
        // A second call on the same thread reuses the GPU; different effects differ.
        let blurred = effect_thumbnail("blur.gaussian".into(), 64, 36).unwrap();
        assert_ne!(plain, blurred);
        assert!(effect_thumbnail("nope".into(), 64, 36).is_err());
    }
}
