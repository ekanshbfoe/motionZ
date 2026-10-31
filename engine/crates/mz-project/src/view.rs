//! Compact snapshots of the document for the UI (the source of truth stays in Rust).

use std::collections::BTreeSet;

use mz_model::content::Content;
use mz_model::{Document, Element, Id};

#[derive(Clone, Debug, PartialEq)]
pub struct ElementView {
    pub id: String,
    pub name: String,
    /// `shape`, `text`, `media`, `audio`, `drawing`, `group`, `adjustment`, `camera`, `null`.
    pub kind: String,
    pub start_ms: i64,
    pub end_ms: i64,
    pub hidden: bool,
    pub locked: bool,
    pub selected: bool,
    /// Timeline times (ms) of keyframes on any of the element's tracks, sorted and deduplicated.
    pub keyframes_ms: Vec<i64>,
    pub media_id: Option<String>,
    pub text: Option<String>,
    /// The timeline row this element shares with split pieces (its own id when alone).
    pub lane: String,
}

#[derive(Clone, Debug, PartialEq)]
pub struct DocView {
    pub revision: u64,
    pub title: String,
    pub width: u32,
    pub height: u32,
    pub fps: f64,
    pub duration_ms: i64,
    /// Bottom to top.
    pub elements: Vec<ElementView>,
    pub undo_label: Option<String>,
    pub redo_label: Option<String>,
    pub dirty: bool,
}

fn keyframe_times(e: &Element) -> Vec<i64> {
    // Every track on the layer's own timeline: fills, strokes, shadows, effects and the rest,
    // not only the transform.
    let mut set = BTreeSet::new();
    let mut copy = e.clone();
    mz_model::visit::visit_tracks(&mut copy, &mut |t| {
        for p in t.key_times() {
            set.insert(e.span.time_at(p));
        }
    });
    set.into_iter().collect()
}

pub fn doc_view(doc: &Document, editor: &mz_edit::Editor) -> DocView {
    let sel = &editor.selection().elements;
    let info = editor.undo_info();
    DocView {
        revision: doc.header.revision,
        title: doc.header.title.clone(),
        width: doc.root.width,
        height: doc.root.height,
        fps: doc.root.frame_rate.as_f64(),
        duration_ms: doc.root.duration,
        elements: doc
            .root
            .elements
            .iter()
            .map(|e| ElementView {
                id: e.id.to_string(),
                name: e.name.clone(),
                kind: e.content.kind_name().to_owned(),
                start_ms: e.span.start,
                end_ms: e.span.end,
                hidden: e.hidden,
                locked: e.locked,
                selected: sel.contains(&e.id),
                keyframes_ms: keyframe_times(e),
                media_id: match &e.content {
                    Content::Media(m) => Some(m.media.to_string()),
                    Content::Audio(a) => Some(a.media.to_string()),
                    _ => None,
                },
                text: match &e.content {
                    Content::Text(t) => Some(t.text.clone()),
                    _ => None,
                },
                lane: e.lane.unwrap_or(e.id).to_string(),
            })
            .collect(),
        undo_label: info.undo,
        redo_label: info.redo,
        dirty: editor.is_dirty(),
    }
}

/// Parses ids sent back from the UI.
pub fn parse_ids(ids: &[String]) -> Result<BTreeSet<Id>, String> {
    ids.iter()
        .map(|s| s.parse::<Id>().map_err(|e| format!("bad id {s}: {e}")))
        .collect()
}

/// Property values of one element at a timeline time, and which properties have a keyframe there.
#[derive(Clone, Debug, PartialEq)]
pub struct PropsView {
    pub position: (f32, f32),
    pub scale: (f32, f32),
    pub rotation: f32,
    pub opacity: f32,
    pub fill_rgba: Option<[f32; 4]>,
    pub text_size: Option<f32>,
    pub volume: Option<f32>,
    pub stroke_width: Option<f32>,
    pub stroke_rgba: Option<[f32; 4]>,
    /// Trim start, end and offset when the stroke is trimmed.
    pub trim: Option<[f32; 3]>,
    pub letter_spacing: Option<f32>,
    pub line_spacing: Option<f32>,
    pub corner_radius: Option<f32>,
    pub shadow_blur: Option<f32>,
    pub shadow_rgba: Option<[f32; 4]>,
    pub shadow_offset: Option<(f32, f32)>,
    pub glow_radius: Option<f32>,
    pub glow_intensity: Option<f32>,
    pub glow_rgba: Option<[f32; 4]>,
    /// Position along z.
    pub depth: f32,
    /// 3D tilt about x and y, degrees.
    pub tilt: (f32, f32),
    /// Shear along x and y, degrees.
    pub skew: (f32, f32),
    /// A camera's field of view.
    pub fov: Option<f32>,
    /// Media time (ms) a time-remapped clip shows.
    pub time_remap: Option<f32>,
    /// A morphing shape's progress, and a following element's place on its path.
    pub morph: Option<f32>,
    pub follow: Option<f32>,
    /// Property names (as used by the edit API) with a keyframe on this frame.
    pub keyed_here: Vec<String>,
    /// Property names that are animated at all.
    pub animated: Vec<String>,
}

#[derive(Default)]
struct Extra {
    stroke_width: Option<f32>,
    stroke_rgba: Option<[f32; 4]>,
    trim: Option<[f32; 3]>,
    letter_spacing: Option<f32>,
    line_spacing: Option<f32>,
    corner_radius: Option<f32>,
    shadow_blur: Option<f32>,
    shadow_rgba: Option<[f32; 4]>,
    shadow_offset: Option<(f32, f32)>,
    glow_radius: Option<f32>,
    glow_intensity: Option<f32>,
    glow_rgba: Option<[f32; 4]>,
    fov: Option<f32>,
    time_remap: Option<f32>,
    morph: Option<f32>,
    follow: Option<f32>,
}

pub fn element_props(doc: &Document, id: Id, at_ms: i64) -> Option<PropsView> {
    use mz_model::paint::Fill;
    let (path, e) = doc.root.find_deep(id)?;
    let ctx = e.ctx_at(doc.root.time_along(&path, at_ms as f64));
    let tv = e.transform.sample(ctx);
    let tol = (500.0 / doc.root.frame_rate.as_f64()) / e.span.duration().max(1) as f64;
    let mut keyed = Vec::new();
    let mut animated = Vec::new();
    let mut note = |name: &str, near: bool, anim: bool| {
        if near {
            keyed.push(name.to_owned());
        }
        if anim {
            animated.push(name.to_owned());
        }
    };
    let t = &e.transform;
    note(
        "position",
        t.position.key_near(ctx.p, tol).is_some(),
        t.position.is_animated(),
    );
    note(
        "depth",
        t.position.key_near(ctx.p, tol).is_some(),
        t.position.is_animated(),
    );
    note(
        "anchor",
        t.anchor.key_near(ctx.p, tol).is_some(),
        t.anchor.is_animated(),
    );
    note(
        "scale",
        t.scale.key_near(ctx.p, tol).is_some(),
        t.scale.is_animated(),
    );
    note(
        "rotation",
        t.rotation.key_near(ctx.p, tol).is_some(),
        t.rotation.is_animated(),
    );
    note(
        "opacity",
        t.opacity.key_near(ctx.p, tol).is_some(),
        t.opacity.is_animated(),
    );
    let (mut fill_rgba, mut text_size, mut volume) = (None, None, None);
    match &e.content {
        Content::Shape(s) => {
            if let Fill::Solid { color } = &s.fill {
                let c = color.sample(ctx);
                fill_rgba = Some([c.r, c.g, c.b, c.a]);
                note(
                    "fillColor",
                    color.key_near(ctx.p, tol).is_some(),
                    color.is_animated(),
                );
            }
        }
        Content::Text(x) => {
            if let Fill::Solid { color } = &x.fill {
                let c = color.sample(ctx);
                fill_rgba = Some([c.r, c.g, c.b, c.a]);
                note(
                    "fillColor",
                    color.key_near(ctx.p, tol).is_some(),
                    color.is_animated(),
                );
            }
            text_size = Some(x.style.size.sample(ctx));
            note(
                "textSize",
                x.style.size.key_near(ctx.p, tol).is_some(),
                x.style.size.is_animated(),
            );
        }
        Content::Audio(a) => {
            volume = Some(a.volume.sample(ctx));
            note(
                "volume",
                a.volume.key_near(ctx.p, tol).is_some(),
                a.volume.is_animated(),
            );
        }
        Content::Media(m) => {
            volume = Some(m.volume.sample(ctx));
            note(
                "volume",
                m.volume.key_near(ctx.p, tol).is_some(),
                m.volume.is_animated(),
            );
        }
        _ => {}
    }
    // Animatable numbers inside styles and decorations.
    let rgba = |c: mz_model::Color| [c.r, c.g, c.b, c.a];
    let mut extra = Extra::default();
    macro_rules! track {
        ($name:expr, $t:expr) => {{
            let t = $t;
            note($name, t.key_near(ctx.p, tol).is_some(), t.is_animated());
            t.sample(ctx)
        }};
    }
    if let Some(st) = &e.decorations.stroke {
        extra.stroke_width = Some(track!("strokeWidth", &st.width));
        extra.stroke_rgba = Some(rgba(track!("strokeColor", &st.color)));
        if let Some(tr) = &st.trim {
            extra.trim = Some([
                track!("trimStart", &tr.start),
                track!("trimEnd", &tr.end),
                track!("trimOffset", &tr.offset),
            ]);
        }
    }
    if let Some(sh) = &e.decorations.shadow {
        extra.shadow_blur = Some(track!("shadowBlur", &sh.blur));
        extra.shadow_rgba = Some(rgba(track!("shadowColor", &sh.color)));
        let o = track!("shadowOffset", &sh.offset);
        extra.shadow_offset = Some((o.x, o.y));
    }
    if let Some(g) = &e.decorations.glow {
        extra.glow_radius = Some(track!("glowRadius", &g.radius));
        extra.glow_intensity = Some(track!("glowIntensity", &g.intensity));
        extra.glow_rgba = Some(rgba(track!("glowColor", &g.color)));
    }
    match &e.content {
        Content::Text(x) => {
            extra.letter_spacing = Some(track!("letterSpacing", &x.style.letter_spacing));
            extra.line_spacing = Some(track!("lineSpacing", &x.style.line_spacing));
        }
        Content::Shape(s) => {
            if let mz_model::content::Geometry::Rect { radius, .. } = &s.geometry {
                extra.corner_radius = Some(track!("cornerRadius", radius));
            }
            if let mz_model::content::Geometry::Morph { amount, .. } = &s.geometry {
                extra.morph = Some(track!("morph", amount));
            }
        }
        Content::Camera(c) => extra.fov = Some(track!("fov", &c.fov)),
        _ => {}
    }
    let timing = match &e.content {
        Content::Media(m) => Some(&m.timing),
        Content::Audio(a) => Some(&a.timing),
        Content::Group(g) => Some(&g.timing),
        _ => None,
    };
    if let Some(r) = timing.and_then(|t| t.remap.as_ref()) {
        extra.time_remap = Some(track!("timeRemap", r));
    }
    if let Some(f) = &e.follow {
        extra.follow = Some(track!("follow", &f.progress));
    }
    let tilt = track!("tilt", &e.transform.tilt);
    let skew = track!("skew", &e.transform.skew);
    Some(PropsView {
        position: (tv.position.x, tv.position.y),
        scale: (tv.scale.x, tv.scale.y),
        rotation: tv.rotation,
        opacity: tv.opacity,
        fill_rgba,
        text_size,
        volume,
        stroke_width: extra.stroke_width,
        stroke_rgba: extra.stroke_rgba,
        trim: extra.trim,
        letter_spacing: extra.letter_spacing,
        line_spacing: extra.line_spacing,
        corner_radius: extra.corner_radius,
        shadow_blur: extra.shadow_blur,
        shadow_rgba: extra.shadow_rgba,
        shadow_offset: extra.shadow_offset,
        glow_radius: extra.glow_radius,
        glow_intensity: extra.glow_intensity,
        glow_rgba: extra.glow_rgba,
        depth: tv.position.z,
        tilt: (tilt.x, tilt.y),
        skew: (skew.x, skew.y),
        fov: extra.fov,
        time_remap: extra.time_remap,
        morph: extra.morph,
        follow: extra.follow,
        keyed_here: keyed,
        animated,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keyframe_marks_cover_every_animated_track() {
        use mz_model::paint::Shadow;
        use mz_model::{Color, Keyframe, Track, Vec2};
        let mut e = Element::new(
            "s",
            mz_time::Lifespan::new(0, 1000),
            mz_model::content::Content::Null,
        );
        e.decorations.shadow = Some(Shadow {
            color: Track::fixed(Color::BLACK),
            offset: Track::fixed(Vec2::new(0.0, 0.0)),
            blur: Track::keyed(vec![Keyframe::new(0.25, 0.0), Keyframe::new(0.75, 10.0)]),
            spread: Track::fixed(0.0),
        });
        assert_eq!(keyframe_times(&e), vec![250, 750]);
    }
}
