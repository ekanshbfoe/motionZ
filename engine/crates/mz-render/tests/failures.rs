//! A layer that cannot be drawn: the preview keeps the rest of the picture, exports stop.

use mz_gpu::egl::{EglContext, Target};
use mz_gpu::Gpu;
use mz_model::content::{
    Content, Geometry, GroupContent, MediaContent, Precompose, Retime, ShapeContent,
};
use mz_model::paint::{Fill, Fit, Shadow};
use mz_model::timing::ClipTiming;
use mz_model::*;
use mz_render::{ImageProvider, RenderRequest, Renderer};
use mz_time::{FrameRate, Lifespan};

/// Hands out a photo wider than any GPU texture.
struct Huge {
    calls: u32,
}

impl ImageProvider for Huge {
    fn image(&mut self, _media: Id) -> Option<(u32, u32, Vec<u8>)> {
        self.calls += 1;
        Some((40_000, 1, vec![255; 40_000 * 4]))
    }
}

fn doc() -> Document {
    let mut doc = Document::new("f", 64, 64, FrameRate::FPS_30, 1000, 0, "test");
    doc.root.background = Color::BLACK;
    let mut photo = Element::new(
        "photo",
        Lifespan::new(0, 1000),
        Content::Media(MediaContent {
            media: Id::from_u128(9),
            size: Vec2::new(32.0, 32.0),
            fit: Fit::Fill,
            timing: ClipTiming::default(),
            volume: Track::fixed(1.0),
            muted: true,
        }),
    );
    photo.transform.position = Track::fixed(Vec3::new(16.0, 32.0, 0.0));
    let mut square = Element::new(
        "square",
        Lifespan::new(0, 1000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Rect {
                size: Track::fixed(Vec2::new(20.0, 20.0)),
                radius: Track::fixed(0.0),
            },
            fill: Fill::solid(Color::WHITE),
        }),
    );
    square.transform.position = Track::fixed(Vec3::new(48.0, 32.0, 0.0));
    doc.root.elements = vec![photo.into(), square.into()];
    doc
}

#[test]
fn a_failing_layer_is_skipped_in_preview_and_fatal_in_export() {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let d = doc();
    let req = RenderRequest {
        document: &d,
        scene: &d.root,
        time: 0.0,
        output: (64, 64),
    };
    let mut huge = Huge { calls: 0 };
    r.keep_going = true;
    let px = r.render_to_rgba8(&req, &mut huge).unwrap();
    // The square above the broken photo is still drawn.
    let at = |x: usize, y: usize| px[(y * 64 + x) * 4];
    assert_eq!(at(48, 32), 255);
    assert!(r.take_layer_error().is_some());
    assert!(r.take_layer_error().is_none(), "reported once");
    // The photo is not decoded again on every frame.
    r.render_to_rgba8(&req, &mut huge).unwrap();
    assert_eq!(huge.calls, 1);

    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut export = Renderer::new(gpu);
    assert!(
        export
            .render_to_rgba8(&req, &mut Huge { calls: 0 })
            .is_err(),
        "exports stop"
    );
}

#[test]
fn huge_shadows_and_nested_scenes_fit_the_gpu() {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let max = gpu.caps().max_texture_size;
    let mut r = Renderer::new(gpu);
    let mut d = doc();
    // A shadow blurred far beyond any texture.
    let square = std::sync::Arc::make_mut(&mut d.root.elements[1]);
    square.decorations.shadow = Some(Shadow {
        color: Track::fixed(Color::rgba(0.0, 0.0, 0.0, 0.5)),
        offset: Track::fixed(Vec2::new(0.0, 0.0)),
        blur: Track::fixed(max as f32 * 4.0),
        spread: Track::fixed(0.0),
    });
    // A fixed-resolution group larger than any texture.
    let mut big = Scene::new(max * 2, max * 2, FrameRate::FPS_30, 1000);
    big.background = Color::WHITE;
    let mut group = Element::new(
        "big",
        Lifespan::new(0, 1000),
        Content::Group(GroupContent {
            scene: big.into(),
            precompose: Precompose::Fixed,
            retime: Retime::default(),
            timing: ClipTiming::default(),
            show_background: true,
        }),
    );
    group.transform.scale = Track::fixed(Vec2::new(0.001, 0.001));
    group.transform.position = Track::fixed(Vec3::new(10.0, 10.0, 0.0));
    d.root.elements.remove(0);
    d.root.elements.push(group.into());
    let req = RenderRequest {
        document: &d,
        scene: &d.root,
        time: 0.0,
        output: (64, 64),
    };
    r.render_to_rgba8(&req, &mut Huge { calls: 0 }).unwrap();
}
