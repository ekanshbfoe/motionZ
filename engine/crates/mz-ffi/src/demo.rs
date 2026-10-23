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

#[cfg_attr(not(target_os = "android"), allow(dead_code))]
/// The A/V sync fixture (blueprint 26 §8.4): a black scene with a one-frame white flash and a
/// 10 ms 1 kHz beep at every whole second. Returns the document and the beep track's media id.
pub fn av_sync_document(fps: mz_time::FrameRate, seconds: i64) -> (Document, Id) {
    let mut doc = Document::new("A/V sync", 640, 360, fps, seconds * 1000, 0, "device");
    doc.root.background = Color::BLACK;
    for s in 1..seconds {
        let start = fps.frame_start(fps.frame_at(s * 1000));
        let end = fps.frame_start(fps.frame_at(s * 1000) + 1);
        let mut flash = Element::new(
            "Flash",
            Lifespan::new(start, end),
            Content::Shape(ShapeContent {
                geometry: Geometry::Rect {
                    size: Track::fixed(Vec2::new(640.0, 360.0)),
                    radius: Track::fixed(0.0),
                },
                fill: Fill::solid(Color::WHITE),
            }),
        );
        flash.transform.position = Track::fixed(Vec3::new(320.0, 180.0, 0.0));
        doc.root.elements.push(Arc::new(flash));
    }
    let id = Id::new();
    doc.media.insert(
        id,
        MediaItem {
            id,
            kind: MediaKind::Audio,
            sha256: String::new(),
            name: "beeps.pcm".into(),
            mime: "audio/raw".into(),
            byte_len: 0,
            width: None,
            height: None,
            rotation: 0,
            duration_ms: Some(seconds * 1000),
            frame_rate: None,
            has_audio: true,
            hdr: false,
        },
    );
    doc.root.elements.push(Arc::new(Element::new(
        "Beeps",
        Lifespan::new(0, seconds * 1000),
        Content::Audio(mz_model::content::AudioContent {
            media: id,
            timing: ClipTiming::default(),
            volume: Track::fixed(1.0),
            preserve_pitch: false,
            fade_in_ms: 0,
            fade_out_ms: 0,
        }),
    )));
    (doc, id)
}

#[cfg_attr(not(target_os = "android"), allow(dead_code))]
/// Mono 48 kHz samples: a 10 ms 1 kHz burst (amplitude 0.5) at every whole second.
pub fn beep_samples(seconds: i64) -> Vec<f32> {
    let rate = 48_000usize;
    let mut s = vec![0.0f32; rate * seconds as usize];
    for sec in 1..seconds as usize {
        for k in 0..rate / 100 {
            s[sec * rate + k] =
                ((std::f64::consts::TAU * 1000.0 * k as f64 / rate as f64).sin() * 0.5) as f32;
        }
    }
    s
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn av_fixture_has_one_flash_per_second_and_a_beep_track() {
        let (doc, id) = av_sync_document(mz_time::FrameRate::FPS_30, 4);
        assert_eq!(doc.root.elements.len(), 4);
        assert!(doc.media.contains_key(&id));
        let b = beep_samples(4);
        assert_eq!(b.len(), 4 * 48_000);
        assert!(b[48_000 + 12].abs() > 0.1 && b[48_000 + 600].abs() == 0.0);
    }
}
