//! Structural style edits (spec 13): fill type, stroke, shadow, glow, borders, font, text layout
//! and geometry. A patch carries document model values, so the UI exchanges the same JSON the
//! project file uses; animatable numbers inside them are set as static values here and keyframed
//! through [`Property`](crate::session::Property).

use mz_model::content::{
    BrushStroke, CameraSettings, Content, FontRef, Geometry, Precompose, Retime, TextAlign,
};
use mz_model::paint::{Border, Fill, Glow, Shadow, Stroke};
use mz_model::text_animator::TextAnimator;
use mz_model::timing::ClipTiming;
use mz_model::{Element, Track};
use serde::{Deserialize, Serialize};

/// Reads a field that is present (possibly `null`) as `Some(value)`, so `null` can mean
/// "remove" while an absent field means "keep".
fn present<'de, D, T>(d: D) -> Result<Option<Option<T>>, D::Error>
where
    D: serde::Deserializer<'de>,
    T: Deserialize<'de>,
{
    Option::<T>::deserialize(d).map(Some)
}

/// Changes to apply; absent fields stay as they are. `stroke`, `shadow` and `glow` are
/// `Some(None)` to remove them.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct StylePatch {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub fill: Option<Fill>,
    #[serde(
        default,
        skip_serializing_if = "Option::is_none",
        deserialize_with = "present"
    )]
    pub stroke: Option<Option<Stroke>>,
    #[serde(
        default,
        skip_serializing_if = "Option::is_none",
        deserialize_with = "present"
    )]
    pub shadow: Option<Option<Shadow>>,
    #[serde(
        default,
        skip_serializing_if = "Option::is_none",
        deserialize_with = "present"
    )]
    pub glow: Option<Option<Glow>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub borders: Option<Vec<Border>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub font: Option<FontRef>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub align: Option<TextAlign>,
    /// `Some(None)` turns wrapping off.
    #[serde(
        default,
        skip_serializing_if = "Option::is_none",
        deserialize_with = "present"
    )]
    pub wrap_width: Option<Option<f32>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub geometry: Option<Geometry>,
    /// Text animators, replacing the current list.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub animators: Option<Vec<TextAnimator>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub camera: Option<CameraSettings>,
    /// Trim, speed, loop, reverse, freeze and remap of a media, audio or group clip.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub timing: Option<ClipTiming>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub precompose: Option<Precompose>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub retime: Option<Retime>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub show_background: Option<bool>,
}

/// The style of one element as the inspector shows it.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct StyleView {
    pub kind: &'static str,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub fill: Option<Fill>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub stroke: Option<Stroke>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub shadow: Option<Shadow>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub glow: Option<Glow>,
    pub borders: Vec<Border>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub font: Option<FontRef>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub align: Option<TextAlign>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub wrap_width: Option<f32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub geometry: Option<Geometry>,
    /// Strokes in a drawing layer.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub drawing_strokes: Option<usize>,
    pub blend: mz_model::paint::BlendMode,
    pub clip_to_below: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub parent: Option<mz_model::Id>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub animators: Option<Vec<TextAnimator>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub camera: Option<CameraSettings>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub timing: Option<ClipTiming>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub precompose: Option<Precompose>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub retime: Option<Retime>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub show_background: Option<bool>,
    /// Size of a group's scene, px.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub group_size: Option<(u32, u32)>,
    /// The layer's shake, if any.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub shake: Option<ShakeView>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub follow: Option<FollowView>,
    /// The library shape a morphing shape becomes.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub morph_to: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ShakeView {
    pub strength: f32,
    pub twist: f32,
    pub speed: f32,
    pub settle: f32,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FollowView {
    pub path: mz_model::Id,
    pub orient: bool,
}

pub fn style_view(e: &Element) -> StyleView {
    let d = &e.decorations;
    let mut v = StyleView {
        kind: e.content.kind_name(),
        fill: None,
        stroke: d.stroke.clone(),
        shadow: d.shadow.clone(),
        glow: d.glow.clone(),
        borders: d.borders.clone(),
        font: None,
        align: None,
        wrap_width: None,
        geometry: None,
        drawing_strokes: None,
        blend: e.blend,
        clip_to_below: e.clip_to_below,
        parent: e.parent,
        animators: None,
        camera: None,
        timing: None,
        precompose: None,
        retime: None,
        show_background: None,
        group_size: None,
        shake: None,
        follow: e.follow.as_ref().map(|f| FollowView {
            path: f.path,
            orient: f.orient,
        }),
        morph_to: None,
    };
    let shake_of = |m: &[mz_model::Modifier]| {
        m.iter().find_map(|m| match m {
            mz_model::Modifier::Shake {
                amplitude,
                frequency,
                settle,
                ..
            } => Some((amplitude.x, *frequency, *settle)),
            _ => None,
        })
    };
    let pos = shake_of(&e.transform.position.modifiers);
    let rot = shake_of(&e.transform.rotation.modifiers);
    if let Some((_, speed, settle)) = pos.or(rot) {
        v.shake = Some(ShakeView {
            strength: pos.map_or(0.0, |p| p.0),
            twist: rot.map_or(0.0, |r| r.0),
            speed,
            settle,
        });
    }
    match &e.content {
        Content::Shape(s) => {
            v.fill = Some(s.fill.clone());
            v.geometry = Some(s.geometry.clone());
            if let Geometry::Morph { to, .. } = &s.geometry {
                if let Geometry::Parametric { shape, .. } = &**to {
                    v.morph_to = Some(shape.clone());
                }
            }
        }
        Content::Text(t) => {
            v.fill = Some(t.fill.clone());
            v.font = Some(t.style.font.clone());
            v.align = Some(t.style.align);
            v.wrap_width = t.style.wrap_width;
            v.animators = Some(t.animators.clone());
        }
        Content::Drawing(dr) => v.drawing_strokes = Some(dr.strokes.len()),
        Content::Camera(c) => v.camera = Some(c.clone()),
        Content::Media(m) => v.timing = Some(m.timing.clone()),
        Content::Audio(a) => v.timing = Some(a.timing.clone()),
        Content::Group(g) => {
            v.timing = Some(g.timing.clone());
            v.precompose = Some(g.precompose);
            v.retime = Some(g.retime.clone());
            v.show_background = Some(g.show_background);
            v.group_size = Some((g.scene.width, g.scene.height));
        }
        _ => {}
    }
    v
}

/// Applies `p` to `e`; fields that do not fit the element's kind are an error.
pub fn apply_style(e: &mut Element, p: &StylePatch) -> Result<(), String> {
    if let Some(fill) = &p.fill {
        match &mut e.content {
            Content::Shape(s) => s.fill = fill.clone(),
            Content::Text(t) => t.fill = fill.clone(),
            _ => return Err("this layer has no fill".into()),
        }
    }
    if let Some(s) = &p.stroke {
        e.decorations.stroke = s.clone();
    }
    if let Some(s) = &p.shadow {
        e.decorations.shadow = s.clone();
    }
    if let Some(g) = &p.glow {
        e.decorations.glow = g.clone();
    }
    if let Some(b) = &p.borders {
        e.decorations.borders = b.clone();
    }
    if p.font.is_some() || p.align.is_some() || p.wrap_width.is_some() {
        let Content::Text(t) = &mut e.content else {
            return Err("not a text layer".into());
        };
        if let Some(f) = &p.font {
            t.style.font = f.clone();
        }
        if let Some(a) = p.align {
            t.style.align = a;
        }
        if let Some(w) = p.wrap_width {
            t.style.wrap_width = w.map(|w| w.max(1.0));
        }
    }
    if let Some(g) = &p.geometry {
        let Content::Shape(s) = &mut e.content else {
            return Err("not a shape layer".into());
        };
        s.geometry = g.clone();
    }
    if let Some(a) = &p.animators {
        let Content::Text(t) = &mut e.content else {
            return Err("not a text layer".into());
        };
        t.animators = a.clone();
    }
    if let Some(c) = &p.camera {
        let Content::Camera(cam) = &mut e.content else {
            return Err("not a camera".into());
        };
        *cam = c.clone();
    }
    if let Some(t) = &p.timing {
        let mut t = t.clone();
        if let Some(sp) = match &t.speed {
            mz_model::timing::Speed::Constant(v) => Some(*v),
            _ => None,
        } {
            t.speed = mz_model::timing::Speed::Constant(sp.clamp(0.01, 100.0));
        }
        if t.in_point < 0 || t.out_point.is_some_and(|o| o <= t.in_point) {
            return Err("the clip must end after it starts".into());
        }
        match &mut e.content {
            Content::Media(m) => m.timing = t,
            Content::Audio(a) => a.timing = t,
            Content::Group(g) => g.timing = t,
            _ => return Err("layer has no clip timing".into()),
        }
    }
    if p.precompose.is_some() || p.retime.is_some() || p.show_background.is_some() {
        let Content::Group(g) = &mut e.content else {
            return Err("not a group".into());
        };
        if let Some(pc) = p.precompose {
            g.precompose = pc;
        }
        if let Some(r) = &p.retime {
            g.retime = r.clone();
        }
        if let Some(b) = p.show_background {
            g.show_background = b;
        }
    }
    Ok(())
}

/// Appends a freehand stroke to a drawing layer.
pub fn add_brush_stroke(e: &mut Element, stroke: BrushStroke) -> Result<(), String> {
    match &mut e.content {
        Content::Drawing(d) => {
            d.strokes.push(stroke);
            Ok(())
        }
        _ => Err("not a drawing layer".into()),
    }
}

/// A fresh stroke for an element without one (the inspector's "add stroke").
pub fn default_stroke() -> Stroke {
    Stroke::solid(mz_model::Color::WHITE, 4.0)
}

/// A soft drop shadow for "add shadow".
pub fn default_shadow() -> Shadow {
    Shadow {
        color: Track::fixed(mz_model::Color::rgba(0.0, 0.0, 0.0, 0.5)),
        offset: Track::fixed(mz_model::Vec2::new(0.0, 8.0)),
        blur: Track::fixed(16.0),
        spread: Track::fixed(0.0),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::content::{ShapeContent, TextContent, TextStyle};
    use mz_model::paint::{Gradient, StrokeAlign};
    use mz_model::Color;
    use mz_time::Lifespan;

    fn shape() -> Element {
        Element::new(
            "s",
            Lifespan::new(0, 1000),
            Content::Shape(ShapeContent {
                geometry: Geometry::Ellipse {
                    size: Track::fixed(mz_model::Vec2::new(10.0, 10.0)),
                },
                fill: Fill::solid(Color::WHITE),
            }),
        )
    }

    #[test]
    fn patches_round_trip_through_json() {
        let p = StylePatch {
            fill: Some(Fill::Gradient(Gradient::default())),
            stroke: Some(Some(default_stroke())),
            shadow: Some(None),
            ..Default::default()
        };
        let json = serde_json::to_string(&p).unwrap();
        assert!(json.contains("\"shadow\":null"), "{json}");
        let back: StylePatch = serde_json::from_str(&json).unwrap();
        assert_eq!(back, p);
        // Absent fields stay absent; explicit nulls remove.
        let only: StylePatch = serde_json::from_str(r#"{"glow":null}"#).unwrap();
        assert_eq!(only.glow, Some(None));
        assert_eq!(only.shadow, None);
    }

    #[test]
    fn clip_timing_must_end_after_it_starts() {
        let mut e = mz_model::fixtures::sample_document()
            .root
            .elements
            .iter()
            .find(|e| matches!(e.content, Content::Audio(_)))
            .map(|e| (**e).clone())
            .unwrap();
        let bad = |in_point, out_point| StylePatch {
            timing: Some(ClipTiming {
                in_point,
                out_point,
                ..Default::default()
            }),
            ..Default::default()
        };
        assert!(apply_style(&mut e, &bad(500, Some(500))).is_err());
        assert!(apply_style(&mut e, &bad(0, Some(0))).is_err());
        assert!(apply_style(&mut e, &bad(-1, None)).is_err());
        assert!(apply_style(&mut e, &bad(500, Some(501))).is_ok());
    }

    #[test]
    fn applies_fill_stroke_and_decorations() {
        let mut e = shape();
        e.decorations.shadow = Some(default_shadow());
        let mut st = default_stroke();
        st.align = StrokeAlign::Inside;
        apply_style(
            &mut e,
            &StylePatch {
                fill: Some(Fill::Gradient(Gradient::default())),
                stroke: Some(Some(st)),
                shadow: Some(None),
                ..Default::default()
            },
        )
        .unwrap();
        let v = style_view(&e);
        assert!(matches!(v.fill, Some(Fill::Gradient(_))));
        assert_eq!(v.stroke.unwrap().align, StrokeAlign::Inside);
        assert!(v.shadow.is_none());
        // Text-only fields on a shape are refused.
        assert!(apply_style(
            &mut e,
            &StylePatch {
                align: Some(TextAlign::Center),
                ..Default::default()
            }
        )
        .is_err());
    }

    #[test]
    fn applies_text_fields() {
        let mut e = Element::new(
            "t",
            Lifespan::new(0, 1000),
            Content::Text(TextContent {
                text: "x".into(),
                style: TextStyle::default(),
                fill: Fill::solid(Color::WHITE),
                animators: Vec::new(),
            }),
        );
        let font = FontRef {
            family: "Lobster".into(),
            weight: 400,
            ..Default::default()
        };
        apply_style(
            &mut e,
            &StylePatch {
                font: Some(font.clone()),
                align: Some(TextAlign::Right),
                wrap_width: Some(Some(300.0)),
                ..Default::default()
            },
        )
        .unwrap();
        let v = style_view(&e);
        assert_eq!(v.font, Some(font));
        assert_eq!(v.align, Some(TextAlign::Right));
        assert_eq!(v.wrap_width, Some(300.0));
        apply_style(
            &mut e,
            &StylePatch {
                wrap_width: Some(None),
                ..Default::default()
            },
        )
        .unwrap();
        assert_eq!(style_view(&e).wrap_width, None);
    }
}
