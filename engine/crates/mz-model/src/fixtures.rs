//! Test fixtures (feature `fixtures`): a document exercising every content kind.

use std::sync::Arc;

use crate::content::*;
use crate::paint::{Border, Decorations, Fill, Fit, Gradient, Shadow, Stroke, StrokeAlign};
use crate::*;
use mz_time::{FrameRate, Lifespan};

pub fn sample_document() -> Document {
    let mut doc = Document::new(
        "Fixture",
        1080,
        1920,
        FrameRate::FPS_30,
        6000,
        1_700_000_000_000,
        "test-device",
    );
    doc.header.id = Id::from_u128(1);
    doc.root.id = Id::from_u128(2);
    let video = Id::from_u128(10);
    doc.media.insert(
        video,
        MediaItem {
            id: video,
            kind: MediaKind::Video,
            sha256: "ab".repeat(32),
            name: "clip.mp4".into(),
            mime: "video/mp4".into(),
            byte_len: 1234,
            width: Some(1920),
            height: Some(1080),
            rotation: 90,
            duration_ms: Some(10_000),
            frame_rate: Some(FrameRate::FPS_29_97),
            has_audio: true,
            hdr: false,
        },
    );
    let span = Lifespan::new(0, 6000);
    let mut shape = Element::new(
        "Box",
        span,
        Content::Shape(ShapeContent {
            geometry: Geometry::Rect {
                size: Track::fixed(Vec2::new(300.0, 200.0)),
                radius: Track::fixed(24.0),
            },
            fill: Fill::Gradient(Gradient::default()),
        }),
    );
    shape.id = Id::from_u128(100);
    shape.transform.position = Track::keyed(vec![
        Keyframe::new(0.0, Vec3::new(0.0, 0.0, 0.0)),
        Keyframe::new(1.0, Vec3::new(540.0, 960.0, 0.0)).eased(Easing::EASE_IN_OUT),
    ]);
    shape.decorations = Decorations {
        stroke: Some(Stroke::solid(Color::WHITE, 4.0)),
        borders: vec![Border {
            color: Track::fixed(Color::BLACK),
            width: Track::fixed(6.0),
            align: StrokeAlign::Outside,
            softness: Track::fixed(0.0),
        }],
        shadow: Some(Shadow {
            color: Track::fixed(Color::rgba(0.0, 0.0, 0.0, 0.5)),
            offset: Track::fixed(Vec2::new(3.0, 3.0)),
            blur: Track::fixed(8.0),
            spread: Track::fixed(0.0),
        }),
        glow: None,
    };
    shape.effects.push(
        EffectInstance::new("blur.gaussian").with("radius", Param::Float(Track::fixed(12.0))),
    );
    shape.blend = BlendMode::Screen;

    let mut text = Element::new(
        "Title",
        span,
        Content::Text(TextContent {
            text: "Hello\nmotionZ".into(),
            style: TextStyle::default(),
            fill: Fill::solid(Color::WHITE),
            animators: Vec::new(),
        }),
    );
    text.id = Id::from_u128(101);
    text.parent = Some(shape.id);

    let mut media = Element::new(
        "Clip",
        span,
        Content::Media(MediaContent {
            media: video,
            size: Vec2::new(1080.0, 1920.0),
            fit: Fit::Fill,
            timing: ClipTiming {
                in_point: 500,
                speed: Speed::Constant(1.5),
                ..Default::default()
            },
            volume: Track::fixed(0.8),
            muted: false,
        }),
    );
    media.id = Id::from_u128(102);

    let mut inner = Scene::new(500, 500, FrameRate::FPS_30, 2000);
    inner.id = Id::from_u128(3);
    let mut dot = Element::new(
        "Dot",
        Lifespan::new(0, 2000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Parametric {
                shape: "star".into(),
                params: Default::default(),
            },
            fill: Fill::solid(Color::rgba(1.0, 0.8, 0.0, 1.0)),
        }),
    );
    dot.id = Id::from_u128(200);
    inner.elements.push(Arc::new(dot));
    let mut group = Element::new(
        "Group",
        span,
        Content::Group(GroupContent {
            scene: Arc::new(inner),
            precompose: Precompose::Dynamic,
            retime: Retime {
                method: RetimeMethod::Loop,
                in_mark: None,
                out_mark: None,
            },
            timing: ClipTiming::default(),
            show_background: false,
        }),
    );
    group.id = Id::from_u128(103);

    let mut cam = Element::new("Camera", span, Content::Camera(CameraSettings::default()));
    cam.id = Id::from_u128(104);
    let mut null = Element::new("Null", span, Content::Null);
    null.id = Id::from_u128(105);
    let mut adj = Element::new("Adjust", span, Content::Adjustment);
    adj.id = Id::from_u128(106);
    let mut draw = Element::new(
        "Sketch",
        span,
        Content::Drawing(DrawingContent {
            strokes: vec![BrushStroke {
                tool: BrushTool::Brush,
                color: Color::WHITE,
                width: 6.0,
                points: vec![
                    BrushPoint {
                        x: 0.0,
                        y: 0.0,
                        pressure: 0.5,
                    },
                    BrushPoint {
                        x: 10.0,
                        y: 4.0,
                        pressure: 1.0,
                    },
                ],
            }],
        }),
    );
    draw.id = Id::from_u128(107);
    let mut audio = Element::new(
        "Music",
        span,
        Content::Audio(AudioContent {
            media: video,
            timing: ClipTiming::default(),
            volume: Track::fixed(1.0),
            preserve_pitch: true,
            fade_in_ms: 200,
            fade_out_ms: 500,
        }),
    );
    audio.id = Id::from_u128(108);

    let shape_with_media_fill = {
        let mut e = Element::new(
            "Masked",
            span,
            Content::Shape(ShapeContent {
                geometry: Geometry::Ellipse {
                    size: Track::fixed(Vec2::new(400.0, 400.0)),
                },
                fill: Fill::Media {
                    media: video,
                    fit: Fit::Fit,
                    timing: ClipTiming::default(),
                },
            }),
        );
        e.id = Id::from_u128(109);
        e
    };

    doc.root.elements = [
        media,
        shape,
        text,
        group,
        cam,
        null,
        adj,
        draw,
        audio,
        shape_with_media_fill,
    ]
    .into_iter()
    .map(Arc::new)
    .collect();
    doc
}
