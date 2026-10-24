//! Starter projects (PLAN.md P13): small, original templates that show what the editor can do
//! (text animators, a 3D camera, groups) and are meant to be edited.

use std::sync::Arc;

use mz_model::content::{
    CameraSettings, Content, Fog, Geometry, ShapeContent, TextAlign, TextContent, TextStyle,
};
use mz_model::easing::Easing;
use mz_model::paint::{Fill, Gradient, GradientKind, GradientStop};
use mz_model::text_animator::{
    RangeSelector, SelectorShape, TextAnimator, TextAnimatorProps, TextUnit,
};
use mz_model::{Color, Document, Element, Keyframe, Track, Vec2, Vec3};
use mz_time::{FrameRate, Lifespan};
use serde::Serialize;

use crate::store::{NewProject, ProjectStore, StoreError};

#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Starter {
    pub id: &'static str,
    pub title: &'static str,
    pub width: u32,
    pub height: u32,
}

pub const STARTERS: [Starter; 4] = [
    Starter {
        id: "title",
        title: "Title card",
        width: 1920,
        height: 1080,
    },
    Starter {
        id: "story",
        title: "Story",
        width: 1080,
        height: 1920,
    },
    Starter {
        id: "cards",
        title: "3D cards",
        width: 1920,
        height: 1080,
    },
    Starter {
        id: "lower-third",
        title: "Lower third",
        width: 1920,
        height: 1080,
    },
];

fn rgb(hex: u32) -> Color {
    Color::rgba(
        ((hex >> 16) & 0xFF) as f32 / 255.0,
        ((hex >> 8) & 0xFF) as f32 / 255.0,
        (hex & 0xFF) as f32 / 255.0,
        1.0,
    )
}

fn keys<T>(points: &[(f64, T)], easing: Easing) -> Track<T>
where
    T: Clone + mz_model::Interpolate + mz_model::track::Modulate,
{
    Track::keyed(
        points
            .iter()
            .map(|(p, v)| Keyframe::new(*p, v.clone()).eased(easing.clone()))
            .collect(),
    )
}

fn shape(name: &str, span: Lifespan, geometry: Geometry, fill: Fill, at: (f32, f32)) -> Element {
    let mut e = Element::new(name, span, Content::Shape(ShapeContent { geometry, fill }));
    e.transform.position = Track::fixed(Vec3::new(at.0, at.1, 0.0));
    e
}

fn rect(w: f32, h: f32, r: f32) -> Geometry {
    Geometry::Rect {
        size: Track::fixed(Vec2::new(w, h)),
        radius: Track::fixed(r),
    }
}

fn text(
    content: &str,
    span: Lifespan,
    size: f32,
    weight: u16,
    color: Color,
    at: (f32, f32),
    animators: Vec<TextAnimator>,
) -> Element {
    let mut style = TextStyle {
        size: Track::fixed(size),
        align: TextAlign::Center,
        ..Default::default()
    };
    style.font.weight = weight;
    let mut e = Element::new(
        content,
        span,
        Content::Text(TextContent {
            text: content.into(),
            style,
            fill: Fill::solid(color),
            animators,
        }),
    );
    e.transform.position = Track::fixed(Vec3::new(at.0, at.1, 0.0));
    e
}

/// Reveals characters (or words) one after another over the first `until` of the clip.
fn reveal(unit: TextUnit, until: f64, rise: f32) -> TextAnimator {
    TextAnimator {
        name: "Reveal".into(),
        selector: RangeSelector {
            start: keys(&[(0.0, 0.0f32), (until, 1.0)], Easing::EASE_OUT),
            unit,
            shape: SelectorShape::RampUp,
            ..Default::default()
        },
        props: TextAnimatorProps {
            opacity: Some(Track::fixed(0.0)),
            position: Some(Track::fixed(Vec2::new(0.0, rise))),
            ..Default::default()
        },
    }
}

fn gradient(a: Color, b: Color) -> Fill {
    Fill::Gradient(Gradient {
        kind: GradientKind::Linear,
        stops: vec![
            GradientStop {
                at: 0.0,
                color: Track::fixed(a),
            },
            GradientStop {
                at: 1.0,
                color: Track::fixed(b),
            },
        ],
        start: Track::fixed(Vec2::new(0.0, 0.0)),
        end: Track::fixed(Vec2::new(1.0, 1.0)),
    })
}

fn build(id: &str, doc: &mut Document) {
    let (w, h) = (doc.root.width as f32, doc.root.height as f32);
    let all = Lifespan::new(0, doc.root.duration);
    let els: Vec<Element> = match id {
        "title" => {
            let mut bar = shape(
                "Accent",
                all,
                rect(0.0, 12.0, 6.0),
                Fill::solid(rgb(0x7C6CF2)),
                (w / 2.0, h * 0.58),
            );
            if let Content::Shape(ShapeContent {
                geometry: Geometry::Rect { size, .. },
                ..
            }) = &mut bar.content
            {
                *size = keys(
                    &[
                        (0.05, Vec2::new(0.0, 12.0)),
                        (0.3, Vec2::new(w * 0.32, 12.0)),
                    ],
                    Easing::EASE_IN_OUT,
                );
            }
            vec![
                shape(
                    "Backdrop",
                    all,
                    rect(w, h, 0.0),
                    gradient(rgb(0x14121F), rgb(0x2B2050)),
                    (w / 2.0, h / 2.0),
                ),
                text(
                    "YOUR TITLE",
                    all,
                    150.0,
                    800,
                    Color::WHITE,
                    (w / 2.0, h * 0.46),
                    vec![reveal(TextUnit::Characters, 0.35, 40.0)],
                ),
                bar,
                text(
                    "A short subtitle goes here",
                    all,
                    54.0,
                    400,
                    rgb(0xC9C4F5),
                    (w / 2.0, h * 0.66),
                    vec![reveal(TextUnit::Words, 0.55, 20.0)],
                ),
            ]
        }
        "story" => vec![
            shape(
                "Backdrop",
                all,
                rect(w, h, 0.0),
                gradient(rgb(0xFF4D6D), rgb(0xFFC857)),
                (w / 2.0, h / 2.0),
            ),
            shape(
                "Card",
                all,
                rect(w * 0.82, h * 0.42, 48.0),
                Fill::solid(Color::rgba(1.0, 1.0, 1.0, 0.92)),
                (w / 2.0, h / 2.0),
            ),
            text(
                "Big news",
                all,
                140.0,
                800,
                rgb(0x1C1A27),
                (w / 2.0, h * 0.43),
                vec![reveal(TextUnit::Characters, 0.3, 60.0)],
            ),
            text(
                "Tap to edit every word",
                all,
                60.0,
                500,
                rgb(0x5B5770),
                (w / 2.0, h * 0.55),
                vec![reveal(TextUnit::Words, 0.5, 30.0)],
            ),
        ],
        "cards" => {
            let mut camera = Element::new(
                "Camera",
                all,
                Content::Camera(CameraSettings {
                    fog: Some(Fog {
                        color: Track::fixed(rgb(0x0E0E12)),
                        near: Track::fixed(200.0),
                        far: Track::fixed(2600.0),
                    }),
                    ..Default::default()
                }),
            );
            camera.transform.position = keys(
                &[
                    (0.0, Vec3::new(w / 2.0, h / 2.0, -300.0)),
                    (1.0, Vec3::new(w / 2.0, h / 2.0, 200.0)),
                ],
                Easing::EASE_IN_OUT,
            );
            let colors = [0x7C6CF2, 0xFF4D6D, 0xFFC857, 0x27AE8F];
            let mut els = vec![
                shape(
                    "Backdrop",
                    all,
                    rect(w * 3.0, h * 3.0, 0.0),
                    Fill::solid(rgb(0x0E0E12)),
                    (w / 2.0, h / 2.0),
                ),
                camera,
            ];
            if let Some(bg) = els.first_mut() {
                bg.transform.position = Track::fixed(Vec3::new(w / 2.0, h / 2.0, 3000.0));
            }
            for (i, c) in colors.iter().enumerate() {
                let k = i as f32;
                let mut card = shape(
                    &format!("Card {}", i + 1),
                    all,
                    rect(520.0, 320.0, 28.0),
                    Fill::solid(rgb(*c)),
                    (0.0, 0.0),
                );
                card.transform.position =
                    Track::fixed(Vec3::new(w * 0.2 + k * w * 0.2, h / 2.0, k * 380.0));
                card.transform.tilt = keys(
                    &[(0.0, Vec2::new(0.0, -35.0)), (1.0, Vec2::new(0.0, 35.0))],
                    Easing::EASE_IN_OUT,
                );
                els.push(card);
            }
            els.push(text(
                "Depth, fog and a moving camera",
                all,
                64.0,
                700,
                Color::WHITE,
                (w / 2.0, h * 0.86),
                vec![reveal(TextUnit::Words, 0.4, 20.0)],
            ));
            els
        }
        _ => {
            let mut plate = shape(
                "Plate",
                all,
                rect(820.0, 150.0, 18.0),
                Fill::solid(rgb(0x7C6CF2)),
                (0.0, 0.0),
            );
            plate.transform.position = keys(
                &[
                    (0.0, Vec3::new(-460.0, h * 0.8, 0.0)),
                    (0.12, Vec3::new(w * 0.27, h * 0.8, 0.0)),
                    (0.88, Vec3::new(w * 0.27, h * 0.8, 0.0)),
                    (1.0, Vec3::new(-460.0, h * 0.8, 0.0)),
                ],
                Easing::EASE_IN_OUT,
            );
            vec![
                plate,
                text(
                    "Ada Lovelace",
                    Lifespan::new(400, doc.root.duration - 500),
                    72.0,
                    800,
                    Color::WHITE,
                    (w * 0.27, h * 0.785),
                    vec![reveal(TextUnit::Characters, 0.25, 20.0)],
                ),
                text(
                    "Mathematician",
                    Lifespan::new(700, doc.root.duration - 500),
                    40.0,
                    500,
                    rgb(0xE6E2FF),
                    (w * 0.27, h * 0.835),
                    vec![reveal(TextUnit::Words, 0.25, 10.0)],
                ),
            ]
        }
    };
    doc.root.elements = els.into_iter().map(Arc::new).collect();
}

impl ProjectStore {
    /// Creates a project from starter `id` (see [`STARTERS`]).
    pub fn create_starter(&self, id: &str, now_ms: i64) -> Result<Document, StoreError> {
        let s = STARTERS
            .iter()
            .find(|s| s.id == id)
            .ok_or_else(|| StoreError::NotFound(id.to_owned()))?;
        let lower_third = s.id == "lower-third";
        let mut doc = self.create(
            &NewProject {
                title: s.title.into(),
                width: s.width,
                height: s.height,
                frame_rate: FrameRate::FPS_30,
                duration_ms: if lower_third { 5000 } else { 6000 },
                // A lower third goes over other footage: transparent by default.
                background: if lower_third {
                    Color::TRANSPARENT
                } else {
                    Color::BLACK
                },
            },
            now_ms,
        )?;
        build(s.id, &mut doc);
        self.save(&doc)?;
        Ok(doc)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_starter_builds_and_round_trips() {
        let s = crate::store::temp_store("starters");
        for st in STARTERS {
            let d = s.create_starter(st.id, 100).unwrap();
            assert!(d.root.elements.len() >= 3, "{}", st.id);
            let (back, _) = s.open(&d.header.id.to_string()).unwrap();
            assert_eq!(back.root.elements.len(), d.root.elements.len());
        }
        assert_eq!(s.list().len(), 4);
        assert!(s.create_starter("nope", 0).is_err());
        std::fs::remove_dir_all(s.root()).unwrap();
    }
}
