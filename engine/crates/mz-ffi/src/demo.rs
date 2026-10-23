//! A built-in animated scene used by the preview smoke test before real projects exist.

use std::sync::Arc;

use mz_model::content::{Content, Geometry, ShapeContent};
use mz_model::paint::Fill;
use mz_model::*;
use mz_time::{FrameRate, Lifespan};

fn square(name: &str, size: f32, color: Color) -> Element {
    Element::new(
        name,
        Lifespan::new(0, 4000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Rect {
                size: Track::fixed(Vec2::new(size, size)),
                radius: Track::fixed(0.0),
            },
            fill: Fill::solid(color),
        }),
    )
}

pub fn demo_document(now_ms: i64) -> Document {
    let mut doc = Document::new("Demo", 1280, 720, FrameRate::FPS_60, 4000, now_ms, "device");
    doc.root.background = Color::rgba(0.07, 0.07, 0.09, 1.0);
    let mut a = square("Orbit", 160.0, Color::rgba(0.42, 0.36, 0.91, 1.0));
    a.transform.position = Track::keyed(vec![
        Keyframe::new(0.0, Vec3::new(200.0, 360.0, 0.0)),
        Keyframe::new(0.5, Vec3::new(1080.0, 360.0, 0.0)).eased(Easing::EASE_IN_OUT),
        Keyframe::new(1.0, Vec3::new(200.0, 360.0, 0.0)).eased(Easing::EASE_IN_OUT),
    ]);
    a.transform.rotation = Track::keyed(vec![Keyframe::new(0.0, 0.0), Keyframe::new(1.0, 360.0)]);
    let mut moon = square("Moon", 48.0, Color::rgba(1.0, 0.8, 0.2, 1.0));
    moon.parent = Some(a.id);
    moon.transform.position = Track::fixed(Vec3::new(140.0, 0.0, 0.0));
    let mut pulse = square("Pulse", 720.0, Color::rgba(0.0, 0.8, 0.7, 1.0));
    pulse.transform.position = Track::fixed(Vec3::new(640.0, 360.0, 0.0));
    pulse.transform.opacity = Track::fixed(0.25).with_modifier(Modifier::Pulse {
        wave: Wave::Sine,
        frequency: 0.5,
        low: 0.2,
        high: 1.0,
    });
    pulse.transform.scale = Track::keyed(vec![
        Keyframe::new(0.0, Vec2::new(0.2, 0.2)),
        Keyframe::new(1.0, Vec2::new(1.0, 1.0)).eased(Easing::Elastic {
            oscillations: 3.0,
            decay: 0.6,
            amplitude: 1.0,
        }),
    ]);
    doc.root.elements = vec![Arc::new(pulse), Arc::new(a), Arc::new(moon)];
    doc
}
