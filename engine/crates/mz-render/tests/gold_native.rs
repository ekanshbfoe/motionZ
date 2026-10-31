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

#[test]
fn echo_keyframes_shows_where_the_layer_was() {
    let mut s = square(true);
    s.effects = vec![effect(
        "com.alightcreative.effects.repeat.echokf",
        &[("seconds", f(0.5))],
    )];
    // At 0.5 s the square is at x 160; half a second earlier it was at 40.
    let px = render(vec![s], 500.0);
    assert!(lit(&px, 160, 90) > 200);
    assert!(lit(&px, 40, 90) > 200, "echo");
    assert!(lit(&px, 100, 90) < 30);
}

#[test]
fn time_quantization_holds_each_step() {
    let mut s = square(true);
    s.effects = vec![effect(
        "com.alightcreative.effects.timequant",
        &[("stepsPerSecond", f(2.0))],
    )];
    // Two steps a second: anywhere in 0..500 ms shows 250 ms (x 100).
    for t in [10.0, 300.0, 490.0] {
        let px = render(vec![s.clone()], t);
        assert!(lit(&px, 100, 90) > 200, "held at {t}");
    }
}

fn text(s: &str) -> Element {
    use mz_model::content::{TextContent, TextStyle};
    let mut e = Element::new(
        "text",
        Lifespan::new(0, 2000),
        Content::Text(TextContent {
            text: s.into(),
            style: TextStyle {
                size: Track::fixed(40.0),
                ..Default::default()
            },
            fill: Fill::solid(Color::WHITE),
            animators: Vec::new(),
        }),
    );
    e.transform.position = Track::fixed(Vec3::new(160.0, 90.0, 0.0));
    e
}

/// The lit area's left, right, top and bottom.
fn extent(px: &[u8]) -> [u32; 4] {
    let mut b = [W, 0, H, 0];
    for y in 0..H {
        for x in 0..W {
            if lit(px, x, y) > 128 {
                b = [b[0].min(x), b[1].max(x), b[2].min(y), b[3].max(y)];
            }
        }
    }
    b
}

#[test]
fn text_spacing_spreads_letters_and_lines() {
    let plain = extent(&render(vec![text("abc\nabc")], 0.0));
    let mut t = text("abc\nabc");
    t.effects = vec![effect(
        "com.alightcreative.effects.textspacing",
        &[("letterspacing", f(0.5)), ("linespacing", f(2.0))],
    )];
    let wide = extent(&render(vec![t], 0.0));
    assert!(
        wide[1] - wide[0] > plain[1] - plain[0] + 20,
        "{plain:?} {wide:?}"
    );
    assert!(
        wide[3] - wide[2] > plain[3] - plain[2] + 20,
        "{plain:?} {wide:?}"
    );
}

#[test]
fn text_transform_moves_the_letters_in_its_range() {
    let plain = extent(&render(vec![text("abcd")], 0.0));
    let mut t = text("abcd");
    t.effects = vec![effect(
        "com.alightcreative.effects.texttransform",
        &[
            ("offset", Param::Vec2(Track::fixed(Vec2::new(0.0, -50.0)))),
            ("end", f(0.5)),
        ],
    )];
    let moved = extent(&render(vec![t], 0.0));
    // The first half rises; the rest stays, so the text spans further up.
    assert!(moved[2] + 40 < plain[2], "{plain:?} {moved:?}");
    assert_eq!(moved[3], plain[3]);
}

#[test]
fn gm_text_animator_bounces_letters_in() {
    let plain = extent(&render(vec![text("abcd")], 0.0));
    let at = |phase: f32| {
        let mut t = text("abcd");
        t.effects = vec![effect(
            "com.goldmotion.effects.aetextbounce",
            &[
                ("shape", Param::Choice("Square - Hard Cut".into())),
                ("start", f(0.0)),
                ("end", f(phase)),
            ],
        )];
        extent(&render(vec![t], 0.0))
    };
    // Bounce In: letters outside the window sit 150 px up (off this frame); fully inside the
    // window they have landed.
    assert!(at(0.0)[2] >= H || at(0.0)[0] >= W, "{:?}", at(0.0));
    assert_eq!(at(1.0), plain);
}

/// An unfilled 100 px square outlined in white, 6 px wide.
fn outline() -> Element {
    let mut e = Element::new(
        "outline",
        Lifespan::new(0, 2000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Rect {
                size: Track::fixed(Vec2::new(100.0, 100.0)),
                radius: Track::fixed(0.0),
            },
            fill: Fill::None,
        }),
    );
    e.transform.position = Track::fixed(Vec3::new(160.0, 90.0, 0.0));
    e.decorations.stroke = Some(mz_model::paint::Stroke::solid(Color::WHITE, 6.0));
    e
}

/// How many of the outline's four side midpoints are drawn.
fn sides(px: &[u8]) -> usize {
    [(160, 40), (210, 90), (160, 140), (110, 90)]
        .iter()
        .filter(|(x, y)| lit(px, *x, *y) > 128)
        .count()
}

#[test]
fn drawing_progress_draws_part_of_the_outline() {
    assert_eq!(sides(&render(vec![outline()], 0.0)), 4);
    let mut o = outline();
    o.effects = vec![effect(
        "com.alightcreative.effects.drawing.progress",
        &[("end", f(50.0))],
    )];
    assert_eq!(sides(&render(vec![o], 0.0)), 2);
}

#[test]
fn stroke_color_overrides_the_outline() {
    let mut o = outline();
    o.effects = vec![effect(
        "com.alightcreative.effects.drawing.strokecolor",
        &[(
            "color",
            Param::Color(Track::fixed(Color::rgba(1.0, 0.0, 0.0, 1.0))),
        )],
    )];
    let px = render(vec![o], 0.0);
    let i = ((40 * W + 160) * 4) as usize;
    assert!(px[i] > 200 && px[i + 1] < 40, "{:?}", &px[i..i + 4]);
}

#[test]
fn morph_path_turns_the_shape_into_the_one_beneath() {
    // A circle beneath, off to the side; the square on top becomes a circle in place.
    let mut circle = Element::new(
        "circle",
        Lifespan::new(0, 2000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Ellipse {
                size: Track::fixed(Vec2::new(100.0, 100.0)),
            },
            fill: Fill::solid(Color::rgba(0.0, 0.0, 1.0, 1.0)),
        }),
    );
    circle.transform.position = Track::fixed(Vec3::new(40.0, 40.0, 0.0));
    let mut sq = square(false);
    sq.content = Content::Shape(ShapeContent {
        geometry: Geometry::Rect {
            size: Track::fixed(Vec2::new(100.0, 100.0)),
            radius: Track::fixed(0.0),
        },
        fill: Fill::solid(Color::WHITE),
    });
    let corner = |px: &[u8]| lit(px, 115, 45);
    assert!(corner(&render(vec![circle.clone(), sq.clone()], 0.0)) > 200);
    sq.effects = vec![effect(
        "com.alightcreative.effect.morphpath",
        &[("progress", f(1.0))],
    )];
    let px = render(vec![circle, sq], 0.0);
    assert!(corner(&px) < 30, "corner cut away");
    assert!(lit(&px, 160, 90) > 200, "still there");
}

#[test]
fn grow_parts_hides_the_layer_until_it_grows() {
    let mut s = square(false);
    s.effects = vec![effect("com.alightcreative.effect.growparts", &[])];
    assert!(lit(&render(vec![s.clone()], 0.0), 160, 90) < 30);
    s.effects[0].params.insert("progress".into(), f(1.0));
    assert!(lit(&render(vec![s], 0.0), 160, 90) > 200);
}
