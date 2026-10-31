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
    /// The picker group, one of [shapes_groups].
    pub group: String,
    /// Extra words the picker's search matches, space-separated.
    pub keywords: String,
    /// Width over height when added.
    pub aspect: f32,
    /// A line: added as an outline, never filled.
    pub open: bool,
    pub params: Vec<ShapeParamInfo>,
}

/// The shape picker's groups, in order.
#[flutter_rust_bridge::frb(sync)]
pub fn shapes_groups() -> Vec<String> {
    mz_vector::shapes::GROUPS
        .iter()
        .map(|g| g.to_string())
        .collect()
}

/// The shape library for the shape picker: the adjustable shapes, then the picture shapes.
#[flutter_rust_bridge::frb(sync)]
pub fn shapes_library() -> Vec<ShapeInfo> {
    mz_vector::shapes::all()
        .map(|d| ShapeInfo {
            id: d.id.into(),
            label: d.label.into(),
            group: d.group.into(),
            keywords: d.keywords.into(),
            aspect: d.aspect,
            open: d.open,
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

/// Shape `shape_id` with its default values in a `width × height` box centred on the origin,
/// as flat commands for drawing the picker's tiles: 0 move x y, 1 line x y, 2 quad cx cy x y,
/// 3 cubic c1x c1y c2x c2y x y, 4 close. Empty for an unknown shape.
#[flutter_rust_bridge::frb(sync)]
pub fn shape_outline(shape_id: String, width: f32, height: f32) -> Vec<f32> {
    mz_vector::shapes::get(&shape_id).map_or_else(Vec::new, |def| {
        mz_vector::shapes::commands(&def.path(width, height, &Default::default()))
    })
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

/// Turns shape layer `element_id` into shape `shape_id` (a library id, or `rectangle`,
/// `rounded`, `ellipse`), keeping its size, colours and animation.
pub fn edit_change_shape(element_id: String, shape_id: String) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| Ok(s.change_shape(e, &shape_id)?))
}

/// Turns shape layer `element_id` into a free path as it looks at `at_ms`, for editing its points.
pub fn edit_shape_to_path(element_id: String, at_ms: f64) -> Result<ProjectView> {
    let e = id(&element_id)?;
    edited(|s| Ok(s.shape_to_path(e, at_ms)?))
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
        // Text inside groups (and inserted elements) needs its fonts as much as top-level text.
        s.document().root.walk(&mut |e, _| {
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
        });
        Ok(out)
    })
}
