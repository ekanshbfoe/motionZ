//! Styles, the shape library, drawing layers and fonts in projects. Style values cross the
//! bridge as JSON in the document's own format (see `mz_project::style`).

use std::path::Path;

use anyhow::{anyhow, Result};
use mz_model::content::{BrushStroke, Content, FontSource};
use mz_model::MediaKind;
use mz_project::style::{style_view, StylePatch};
use mz_project::Session;

use super::project::{edited, id, with_session, ProjectView};
use crate::{fonts_state, preview_state};

/// The style of one layer as JSON (fill, stroke, decorations, font, geometry).
#[flutter_rust_bridge::frb(sync)]
pub fn project_element_style(element_id: String) -> Result<String> {
    let e = id(&element_id)?;
    with_session(|s, _| {
        let (_, el) = s
            .document()
            .root
            .find_deep(e)
            .ok_or_else(|| anyhow!("element not found"))?;
        Ok(serde_json::to_string(&style_view(el))?)
    })
}

/// Applies a style patch (JSON; absent fields stay, `null` removes a decoration).
pub fn edit_set_style(
    element_id: String,
    patch_json: String,
    gesture: bool,
) -> Result<ProjectView> {
    let e = id(&element_id)?;
    let patch: StylePatch =
        serde_json::from_str(&patch_json).map_err(|err| anyhow!("bad style patch: {err}"))?;
    edited(|s| Ok(s.set_style(e, &patch, gesture)?))
}

pub struct ShapeParamInfo {
    pub name: String,
    pub default_value: f32,
    pub min: f32,
    pub max: f32,
}

pub struct ShapeInfo {
    pub id: String,
    pub label: String,
    pub params: Vec<ShapeParamInfo>,
}

/// The parametric shape library for the shape picker.
#[flutter_rust_bridge::frb(sync)]
pub fn shapes_library() -> Vec<ShapeInfo> {
    mz_vector::shapes::LIBRARY
        .iter()
        .map(|d| ShapeInfo {
            id: d.id.into(),
            label: d.label.into(),
            params: d
                .params
                .iter()
                .map(|p| ShapeParamInfo {
                    name: p.name.into(),
                    default_value: p.default,
                    min: p.min,
                    max: p.max,
                })
                .collect(),
        })
        .collect()
}

pub fn edit_add_library_shape(shape_id: String, at_ms: i64) -> Result<ProjectView> {
    let def =
        mz_vector::shapes::get(&shape_id).ok_or_else(|| anyhow!("unknown shape {shape_id}"))?;
    edited(|s| {
        s.add_library_shape(def.id, def.label, at_ms)
            .map(|_| ())
            .map_err(Into::into)
    })
}

/// Adds a pen-tool shape: `geometry_json` is a document `Geometry` of type `path`.
pub fn edit_add_path(geometry_json: String, at_ms: i64) -> Result<ProjectView> {
    let g: mz_model::content::Geometry =
        serde_json::from_str(&geometry_json).map_err(|err| anyhow!("bad path: {err}"))?;
    edited(|s| s.add_path_shape(g, at_ms).map(|_| ()).map_err(Into::into))
}

pub fn edit_add_drawing(at_ms: i64) -> Result<ProjectView> {
    edited(|s| s.add_drawing(at_ms).map(|_| ()).map_err(Into::into))
}

/// Appends a stroke (JSON `BrushStroke`, points in the layer's local pixels) to a drawing.
pub fn edit_add_brush_stroke(element_id: String, stroke_json: String) -> Result<ProjectView> {
    let e = id(&element_id)?;
    let stroke: BrushStroke =
        serde_json::from_str(&stroke_json).map_err(|err| anyhow!("bad stroke: {err}"))?;
    edited(|s| Ok(s.add_brush_stroke(e, stroke)?))
}

fn push_fonts() {
    let fonts = fonts_state::current();
    preview_state::with(|s| {
        if let Some(p) = &s.player {
            let _ = p.set_fonts(fonts);
        }
    });
}

/// Imports a font file into the open project and registers it. Returns its family names.
pub fn edit_import_font(path: String, name: String) -> Result<Vec<String>> {
    with_session(|s, cache| {
        let media = s.import_font(Path::new(&path), &name)?;
        let file = s
            .media_path(media)
            .ok_or_else(|| anyhow!("font media missing"))?;
        let families =
            fonts_state::register(&file, FontSource::User).map_err(|e| anyhow!("{e}"))?;
        super::project::push_preview(s, cache);
        Ok(families)
    })
    .inspect(|_| push_fonts())
}

/// Registers the open project's imported fonts (called when a project opens).
pub(crate) fn register_project_fonts(s: &Session) {
    let fonts: Vec<_> = s
        .document()
        .media
        .values()
        .filter(|m| m.kind == MediaKind::Font)
        .filter_map(|m| s.media_path(m.id))
        .collect();
    for f in fonts {
        let _ = fonts_state::register(&f, FontSource::User);
    }
    push_fonts();
}

/// A Google font a text layer uses that is not on this device yet.
pub struct FontNeed {
    pub family: String,
    pub weight: u16,
    pub italic: bool,
}

/// Google fonts the open project uses but this device lacks (the app downloads them).
#[flutter_rust_bridge::frb(sync)]
pub fn project_fonts_needed() -> Result<Vec<FontNeed>> {
    let store = fonts_state::current();
    with_session(|s, _| {
        let mut out: Vec<FontNeed> = Vec::new();
        let mut visit = |els: &[std::sync::Arc<mz_model::Element>]| {
            for e in els {
                if let Content::Text(t) = &e.content {
                    let f = &t.style.font;
                    if f.source == FontSource::Google
                        && !store.has_family(&f.family)
                        && !out
                            .iter()
                            .any(|n| n.family == f.family && n.weight == f.weight)
                    {
                        out.push(FontNeed {
                            family: f.family.clone(),
                            weight: f.weight,
                            italic: f.italic,
                        });
                    }
                }
            }
        };
        visit(&s.document().root.elements);
        Ok(out)
    })
}
