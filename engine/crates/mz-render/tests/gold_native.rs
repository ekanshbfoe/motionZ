//! Gold's native effects (no shader in their XML) rendered on small scenes: copies land where
//! they should, time effects show the right moment, element effects change the element.

use std::sync::Arc;

use mz_effects::{default_instance, registry};
use mz_gpu::egl::{EglContext, Target};
use mz_gpu::Gpu;
use mz_model::content::{Content, Geometry, ShapeContent};
use mz_model::effect::{EffectInstance, Param};
use mz_model::paint::Fill;
use mz_model::*;
use mz_render::{NoImages, RenderRequest, Renderer};
use mz_time::{FrameRate, Lifespan};

const W: u32 = 320;
const H: u32 = 180;

fn renderer() -> Renderer {
    thread_local! {
        static CTX: EglContext = EglContext::new(Target::Headless).unwrap();
    }
    CTX.with(|ctx| {
        let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
        Renderer::new(gpu)
    })
}

fn effect(id: &str, params: &[(&str, Param)]) -> EffectInstance {
    let mut e = default_instance(registry().get(id).expect(id));
    for (k, v) in params {
        e.params.insert((*k).to_owned(), v.clone());
    }
    e
}

fn f(v: f32) -> Param {
    Param::Float(Track::fixed(v))
}

/// A white 20 px square, moving from x 40 to 280 over its first second.
fn square(moving: bool) -> Element {
    let mut e = Element::new(
        "square",
        Lifespan::new(0, 2000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Rect {
                size: Track::fixed(Vec2::new(20.0, 20.0)),
                radius: Track::fixed(0.0),
            },
            fill: Fill::solid(Color::WHITE),
        }),
    );
    e.transform.position = if moving {
        Track::keyed(vec![
            Keyframe::new(0.0, Vec3::new(40.0, 90.0, 0.0)),
            Keyframe::new(0.5, Vec3::new(280.0, 90.0, 0.0)),
        ])
    } else {
        Track::fixed(Vec3::new(160.0, 90.0, 0.0))
    };
    e
}

fn render(elements: Vec<Element>, t: f64) -> Vec<u8> {
    let mut doc = Document::new("native", W, H, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::BLACK;
    doc.root.elements = elements.into_iter().map(Arc::new).collect();
    let req = RenderRequest {
        document: &doc,
        scene: &doc.root,
        time: t,
        output: (W, H),
    };
    renderer().render_to_rgba8(&req, &mut NoImages).unwrap()
}

/// Brightness 0..255 at a pixel.
fn lit(px: &[u8], x: u32, y: u32) -> u8 {
    px[((y * W + x) * 4) as usize]
}

#[test]
fn grid_repeat_fills_a_grid_around_the_layer() {
    let mut s = square(false);
    s.effects = vec![effect(
        "com.alightcreative.effects.repeat.grid",
        &[
            ("count", f(3.0)),
            ("position", Param::Vec2(Track::fixed(Vec2::new(60.0, 40.0)))),
        ],
    )];
    let px = render(vec![s], 0.0);
    for (x, y) in [(100, 50), (160, 90), (220, 130), (100, 130)] {
        assert!(lit(&px, x, y) > 200, "copy at {x},{y}");
    }
    assert!(lit(&px, 130, 70) < 30, "gap between copies");
}

#[test]
fn radial_repeat_tints_copies_with_the_fill_colour() {
    let mut s = square(false);
    s.effects = vec![effect(
        "com.alightcreative.effects.repeat.radial",
        &[
            ("count", f(4.0)),
            ("radius", f(50.0)),
            ("blend", f(2.0)),
            (
                "fillColor",
                Param::Color(Track::fixed(Color::rgba(1.0, 0.0, 0.0, 1.0))),
            ),
        ],
    )];
    let px = render(vec![s], 0.0);
    // Top, right, bottom and left of the layer, all red.
    for (x, y) in [(160, 40), (210, 90), (160, 140), (110, 90)] {
        let i = ((y * W + x) * 4) as usize;
        assert!(px[i] > 200 && px[i + 1] < 40, "red copy at {x},{y}");
    }
    assert!(lit(&px, 160, 90) < 30, "nothing left in the middle");
}
