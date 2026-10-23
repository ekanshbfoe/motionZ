//! Host golden frames for the v0 compositor (Mesa llvmpipe).

use std::path::Path;
use std::sync::Arc;

use mz_gpu::egl::{EglContext, Target};
use mz_gpu::Gpu;
use mz_model::content::{Content, Geometry, MediaContent, ShapeContent};
use mz_model::paint::{Fill, Fit};
use mz_model::*;
use mz_render::{ImageProvider, RenderRequest, Renderer};
use mz_testkit::golden::{assert_golden, Tolerance};
use mz_testkit::image::Rgba8Image;
use mz_time::{FrameRate, Lifespan};

struct Checker;

impl ImageProvider for Checker {
    fn image(&mut self, _media: Id) -> Option<(u32, u32, Vec<u8>)> {
        let img = Rgba8Image::from_fn(8, 4, |x, y| {
            if (x + y) % 2 == 0 {
                [255, 200, 0, 255]
            } else {
                [20, 20, 160, 255]
            }
        });
        Some((8, 4, img.pixels))
    }
}

fn rect(name: &str, w: f32, h: f32, color: Color) -> Element {
    Element::new(
        name,
        Lifespan::new(0, 2000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Rect {
                size: Track::fixed(Vec2::new(w, h)),
                radius: Track::fixed(0.0),
            },
            fill: Fill::solid(color),
        }),
    )
}

fn scene() -> Document {
    let mut doc = Document::new("g", 320, 180, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.1, 0.1, 0.12, 1.0);
    let mut mover = rect("mover", 40.0, 40.0, Color::rgba(1.0, 0.3, 0.3, 1.0));
    mover.transform.position = Track::keyed(vec![
        Keyframe::new(0.0, Vec3::new(40.0, 90.0, 0.0)),
        Keyframe::new(1.0, Vec3::new(280.0, 90.0, 0.0)).eased(Easing::EASE_IN_OUT),
    ]);
    mover.transform.rotation =
        Track::keyed(vec![Keyframe::new(0.0, 0.0), Keyframe::new(1.0, 180.0)]);
    let mut child = rect("child", 12.0, 12.0, Color::WHITE);
    child.parent = Some(mover.id);
    child.transform.position = Track::fixed(Vec3::new(30.0, 0.0, 0.0));
    let mut glass = rect("glass", 300.0, 60.0, Color::rgba(0.2, 0.6, 1.0, 1.0));
    glass.transform.position = Track::fixed(Vec3::new(160.0, 40.0, 0.0));
    glass.transform.opacity = Track::fixed(0.5);
    let media_id = Id::from_u128(5);
    let mut img = Element::new(
        "img",
        Lifespan::new(500, 2000),
        Content::Media(MediaContent {
            media: media_id,
            size: Vec2::new(80.0, 40.0),
            fit: Fit::Stretch,
            timing: ClipTiming::default(),
            volume: Track::fixed(1.0),
            muted: true,
        }),
    );
    img.transform.position = Track::fixed(Vec3::new(160.0, 150.0, 0.0));
    doc.root.elements = vec![
        Arc::new(img),
        Arc::new(mover),
        Arc::new(child),
        Arc::new(glass),
    ];
    doc
}

#[test]
fn compositor_frames() {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let doc = scene();
    for (t, name) in [(0.0, "t0000"), (1000.0, "t1000"), (1999.0, "t1999")] {
        let req = RenderRequest {
            document: &doc,
            scene: &doc.root,
            time: t,
            output: (320, 180),
        };
        let px = r.render_to_rgba8(&req, &mut Checker).unwrap();
        let img = Rgba8Image {
            width: 320,
            height: 180,
            pixels: px,
        };
        assert_golden(
            Path::new(env!("CARGO_MANIFEST_DIR")),
            "host",
            &format!("compositor_{name}"),
            &img,
            Tolerance::EXACT_ISH,
        );
    }
}

#[test]
fn letterboxes_into_other_aspect() {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let doc = scene();
    let req = RenderRequest {
        document: &doc,
        scene: &doc.root,
        time: 0.0,
        output: (160, 160),
    };
    let px = r.render_to_rgba8(&req, &mut Checker).unwrap();
    let img = Rgba8Image {
        width: 160,
        height: 160,
        pixels: px,
    };
    // 320×180 scaled by 0.5 → 160×90 centred: rows 0..35 are transparent bars.
    assert_eq!(img.get(80, 10), [0, 0, 0, 0]);
    assert_eq!(img.get(80, 150), [0, 0, 0, 0]);
    assert_eq!(img.get(2, 80)[3], 255);
}
