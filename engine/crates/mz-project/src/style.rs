//! Structural style edits (spec 13): fill type, stroke, shadow, glow, borders, font, text layout
//! and geometry. A patch carries document model values, so the UI exchanges the same JSON the
//! project file uses; animatable numbers inside them are set as static values here and keyframed
//! through [`Property`](crate::session::Property).

use mz_model::content::{BrushStroke, Content, FontRef, Geometry, TextAlign};
use mz_model::paint::{Border, Fill, Glow, Shadow, Stroke};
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
    };
    match &e.content {
        Content::Shape(s) => {
            v.fill = Some(s.fill.clone());
            v.geometry = Some(s.geometry.clone());
        }
        Content::Text(t) => {
            v.fill = Some(t.fill.clone());
            v.font = Some(t.style.font.clone());
            v.align = Some(t.style.align);
            v.wrap_width = t.style.wrap_width;
        }
        Content::Drawing(dr) => v.drawing_strokes = Some(dr.strokes.len()),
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
