//! Host golden frames for the v0 compositor (Mesa llvmpipe).

use std::path::Path;
use std::sync::Arc;

use mz_gpu::egl::{EglContext, Target};
use mz_gpu::Gpu;
use mz_model::content::{Content, Geometry, MediaContent, ShapeContent};
use mz_model::effect::Param;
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

fn shape(name: &str, geometry: Geometry, at: (f32, f32), color: Color) -> Element {
    let mut e = Element::new(
        name,
        Lifespan::new(0, 2000),
        Content::Shape(ShapeContent {
            geometry,
            fill: Fill::solid(color),
        }),
    );
    e.transform.position = Track::fixed(Vec3::new(at.0, at.1, 0.0));
    e
}

fn parametric(id: &str, size: f32, params: &[(&str, f32)]) -> Geometry {
    let mut p: std::collections::BTreeMap<String, Param> = params
        .iter()
        .map(|(k, v)| (k.to_string(), Param::Float(Track::fixed(*v))))
        .collect();
    p.insert(
        "size".into(),
        Param::Vec2(Track::fixed(Vec2::new(size, size))),
    );
    Geometry::Parametric {
        shape: id.into(),
        params: p,
    }
}

#[test]
fn vector_shapes_with_msaa() {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("shapes", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.08, 0.08, 0.1, 1.0);
    let mut rr = shape(
        "rounded",
        Geometry::Rect {
            size: Track::fixed(Vec2::new(90.0, 60.0)),
            radius: Track::fixed(14.0),
        },
        (70.0, 70.0),
        Color::rgba(0.48, 0.42, 0.95, 1.0),
    );
    rr.transform.rotation = Track::fixed(20.0);
    let mut bubble = shape(
        "bubble",
        parametric("bubble", 100.0, &[("tail", 0.25)]),
        (400.0, 200.0),
        Color::WHITE,
    );
    bubble.decorations.stroke = Some(mz_model::paint::Stroke::solid(
        Color::rgba(1.0, 0.3, 0.4, 1.0),
        4.0,
    ));
    let mut wave = shape(
        "wave",
        parametric("wave", 140.0, &[("cycles", 2.5)]),
        (240.0, 225.0),
        Color::TRANSPARENT,
    );
    if let Content::Shape(s) = &mut wave.content {
        s.fill = Fill::None;
    }
    wave.decorations.stroke = Some(mz_model::paint::Stroke::solid(
        Color::rgba(0.3, 0.9, 0.7, 1.0),
        6.0,
    ));
    doc.root.elements = vec![
        Arc::new(rr),
        Arc::new(shape(
            "star",
            parametric("star", 100.0, &[("points", 5.0), ("inner", 0.42)]),
            (190.0, 70.0),
            Color::rgba(1.0, 0.8, 0.25, 1.0),
        )),
        Arc::new(shape(
            "ring",
            parametric("ring", 90.0, &[("inner", 0.55)]),
            (300.0, 70.0),
            Color::rgba(0.25, 0.65, 1.0, 1.0),
        )),
        Arc::new(shape(
            "heart",
            parametric("heart", 90.0, &[]),
            (410.0, 70.0),
            Color::rgba(1.0, 0.3, 0.45, 1.0),
        )),
        Arc::new(shape(
            "gear",
            parametric("gear", 100.0, &[("teeth", 12.0)]),
            (80.0, 200.0),
            Color::rgba(0.7, 0.7, 0.75, 1.0),
        )),
        Arc::new(shape(
            "ellipse",
            Geometry::Ellipse {
                size: Track::fixed(Vec2::new(110.0, 60.0)),
            },
            (220.0, 160.0),
            Color::rgba(0.9, 0.5, 0.2, 0.7),
        )),
        Arc::new(bubble),
        Arc::new(wave),
    ];
    let req = RenderRequest {
        document: &doc,
        scene: &doc.root,
        time: 0.0,
        output: (480, 270),
    };
    let px = r.render_to_rgba8(&req, &mut Checker).unwrap();
    let img = Rgba8Image {
        width: 480,
        height: 270,
        pixels: px,
    };
    // The ring's centre is empty (hole), its band is blue.
    assert!(img.get(300, 70)[2] < 60, "{:?}", img.get(300, 70));
    assert!(img.get(300 + 37, 70)[2] > 200);
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "vector_shapes",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn text_layout_and_rendering() {
    use mz_model::content::{TextAlign, TextContent, TextStyle};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("text", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.08, 0.08, 0.1, 1.0);
    let text = |s: &str,
                size: f32,
                weight: u16,
                align: TextAlign,
                wrap: Option<f32>,
                at: (f32, f32),
                color: Color| {
        let mut style = TextStyle {
            size: Track::fixed(size),
            align,
            wrap_width: wrap,
            ..Default::default()
        };
        style.font.weight = weight;
        let mut e = Element::new(
            "t",
            Lifespan::new(0, 2000),
            Content::Text(TextContent {
                text: s.into(),
                style,
                fill: Fill::solid(color),
                animators: Vec::new(),
            }),
        );
        e.transform.position = Track::fixed(Vec3::new(at.0, at.1, 0.0));
        e
    };
    let mut outlined = text(
        "Outline",
        52.0,
        800,
        TextAlign::Center,
        None,
        (330.0, 200.0),
        Color::rgba(1.0, 0.8, 0.25, 1.0),
    );
    outlined.decorations.stroke = Some(mz_model::paint::Stroke::solid(Color::BLACK, 3.0));
    doc.root.elements = vec![
        Arc::new(text(
            "motionZ",
            64.0,
            700,
            TextAlign::Center,
            None,
            (240.0, 50.0),
            Color::WHITE,
        )),
        Arc::new(text(
            "Wrapped text keeps to its width and stays left aligned.",
            18.0,
            400,
            TextAlign::Left,
            Some(200.0),
            (120.0, 160.0),
            Color::rgba(0.8, 0.8, 0.9, 1.0),
        )),
        Arc::new(outlined),
    ];
    let req = RenderRequest {
        document: &doc,
        scene: &doc.root,
        time: 0.0,
        output: (480, 270),
    };
    let px = r.render_to_rgba8(&req, &mut Checker).unwrap();
    let img = Rgba8Image {
        width: 480,
        height: 270,
        pixels: px,
    };
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "text",
        &img,
        Tolerance::EXACT_ISH,
    );
}

fn grad(
    kind: mz_model::paint::GradientKind,
    stops: &[(f32, Color)],
    start: Vec2,
    end: Vec2,
) -> Fill {
    use mz_model::paint::{Gradient, GradientStop};
    Fill::Gradient(Gradient {
        kind,
        stops: stops
            .iter()
            .map(|(at, c)| GradientStop {
                at: *at,
                color: Track::fixed(*c),
            })
            .collect(),
        start: Track::fixed(start),
        end: Track::fixed(end),
    })
}

#[test]
fn gradient_and_media_fills() {
    use mz_model::content::{TextAlign, TextContent, TextStyle};
    use mz_model::paint::GradientKind;
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("fills", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.08, 0.08, 0.1, 1.0);
    let violet = Color::rgba(0.48, 0.42, 0.95, 1.0);
    let orange = Color::rgba(1.0, 0.55, 0.2, 1.0);
    let with_fill = |mut e: Element, fill: Fill| {
        match &mut e.content {
            Content::Shape(s) => s.fill = fill,
            Content::Text(t) => t.fill = fill,
            _ => {}
        }
        e
    };
    let linear = with_fill(
        shape(
            "linear",
            Geometry::Rect {
                size: Track::fixed(Vec2::new(120.0, 70.0)),
                radius: Track::fixed(10.0),
            },
            (80.0, 55.0),
            Color::WHITE,
        ),
        grad(
            GradientKind::Linear,
            &[(0.0, violet), (0.5, Color::WHITE), (1.0, orange)],
            Vec2::new(0.0, 0.0),
            Vec2::new(1.0, 1.0),
        ),
    );
    let radial = with_fill(
        shape(
            "radial",
            Geometry::Ellipse {
                size: Track::fixed(Vec2::new(100.0, 100.0)),
            },
            (220.0, 55.0),
            Color::WHITE,
        ),
        grad(
            GradientKind::Radial,
            &[(0.0, Color::WHITE), (1.0, Color::rgba(0.2, 0.6, 1.0, 0.0))],
            Vec2::new(0.5, 0.5),
            Vec2::new(1.0, 0.5),
        ),
    );
    let sweep = with_fill(
        shape(
            "sweep",
            parametric("star", 110.0, &[("points", 6.0), ("inner", 0.5)]),
            (360.0, 60.0),
            Color::WHITE,
        ),
        grad(
            GradientKind::Sweep,
            &[
                (0.0, Color::rgba(1.0, 0.2, 0.3, 1.0)),
                (0.33, Color::rgba(1.0, 0.9, 0.2, 1.0)),
                (0.66, Color::rgba(0.2, 0.8, 1.0, 1.0)),
                (1.0, Color::rgba(1.0, 0.2, 0.3, 1.0)),
            ],
            Vec2::new(0.5, 0.5),
            Vec2::new(1.0, 0.5),
        ),
    );
    let media_id = Id::from_u128(5);
    let media_fill = Fill::Media {
        media: media_id,
        fit: Fit::Fill,
        timing: ClipTiming::default(),
    };
    let heart = with_fill(
        shape(
            "heart",
            parametric("heart", 100.0, &[]),
            (80.0, 190.0),
            Color::WHITE,
        ),
        media_fill,
    );
    // A 2:1 image in a square frame with Fill: cropped to the frame, not spilling out.
    let mut cropped = Element::new(
        "cropped",
        Lifespan::new(0, 2000),
        Content::Media(MediaContent {
            media: media_id,
            size: Vec2::new(70.0, 70.0),
            fit: Fit::Fill,
            timing: ClipTiming::default(),
            volume: Track::fixed(1.0),
            muted: true,
        }),
    );
    cropped.transform.position = Track::fixed(Vec3::new(200.0, 190.0, 0.0));
    let mut style = TextStyle {
        size: Track::fixed(56.0),
        align: TextAlign::Center,
        ..Default::default()
    };
    style.font.weight = 800;
    let mut text = Element::new(
        "text",
        Lifespan::new(0, 2000),
        Content::Text(TextContent {
            text: "Fill".into(),
            style,
            fill: grad(
                GradientKind::Linear,
                &[
                    (0.0, Color::rgba(1.0, 0.85, 0.3, 1.0)),
                    (1.0, Color::rgba(1.0, 0.3, 0.5, 1.0)),
                ],
                Vec2::new(0.5, 0.0),
                Vec2::new(0.5, 1.0),
            ),
            animators: Vec::new(),
        }),
    );
    text.transform.position = Track::fixed(Vec3::new(355.0, 190.0, 0.0));
    doc.root.elements = vec![
        Arc::new(linear),
        Arc::new(radial),
        Arc::new(sweep),
        Arc::new(heart),
        Arc::new(cropped),
        Arc::new(text),
    ];
    let req = RenderRequest {
        document: &doc,
        scene: &doc.root,
        time: 0.0,
        output: (480, 270),
    };
    let px = r.render_to_rgba8(&req, &mut Checker).unwrap();
    let img = Rgba8Image {
        width: 480,
        height: 270,
        pixels: px,
    };
    // Linear: violet at the top-left corner region, orange at the bottom-right.
    let tl = img.get(30, 30);
    let br = img.get(130, 80);
    assert!(tl[2] > tl[1] && tl[0] < 200, "{tl:?}");
    assert!(br[0] > 200 && br[2] < 120, "{br:?}");
    // Radial: bright centre, fading to the background at the rim.
    assert!(img.get(220, 55)[0] > 240);
    // Cropped media stays inside its 70×70 frame.
    let bg = img.get(150, 190);
    assert!(bg[0] < 40 && bg[1] < 40, "{bg:?}");
    assert!(img.get(200, 190)[3] == 255);
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "fills",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn stroke_dashes_trim_and_line_ends() {
    use mz_model::content::{Contour, PathPoint};
    use mz_model::paint::{LineCap, LineEnd, Stroke, Trim};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("strokes", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.08, 0.08, 0.1, 1.0);
    let outlined = |mut e: Element, st: Stroke| {
        if let Content::Shape(s) = &mut e.content {
            s.fill = Fill::None;
        }
        e.decorations.stroke = Some(st);
        e
    };
    let pt = |x: f32, y: f32| PathPoint {
        pos: Track::fixed(Vec2::new(x, y)),
        handle_in: None,
        handle_out: None,
    };
    let open_path = |points: Vec<PathPoint>| Geometry::Path {
        contours: vec![Contour {
            closed: false,
            hole: false,
            points,
        }],
    };
    let mut dashed = Stroke::solid(Color::rgba(0.48, 0.42, 0.95, 1.0), 5.0);
    dashed.dashes = vec![14.0, 8.0];
    dashed.cap = LineCap::Butt;
    let mut trimmed = Stroke::solid(Color::rgba(0.3, 0.9, 0.7, 1.0), 10.0);
    trimmed.trim = Some(Trim {
        start: Track::fixed(0.0),
        end: Track::fixed(0.7),
        offset: Track::fixed(0.1),
    });
    let mut arrow = Stroke::solid(Color::rgba(1.0, 0.8, 0.25, 1.0), 4.0);
    arrow.start = LineEnd::CircleFilled;
    arrow.end = LineEnd::ArrowFilled;
    arrow.end_scale = 3.0;
    let mut dotted = Stroke::solid(Color::WHITE, 6.0);
    dotted.dashes = vec![0.0, 14.0];
    dotted.start = LineEnd::Diamond;
    dotted.end = LineEnd::Bar;
    dotted.end_scale = 3.0;
    let mut wavy = Stroke::solid(Color::rgba(1.0, 0.35, 0.45, 1.0), 5.0);
    wavy.start = LineEnd::Arrow;
    wavy.end = LineEnd::SquareFilled;
    wavy.end_scale = 2.5;
    wavy.trim = Some(Trim {
        start: Track::fixed(0.1),
        end: Track::fixed(0.9),
        offset: Track::fixed(0.0),
    });
    doc.root.elements = vec![
        Arc::new(outlined(
            shape(
                "dashed",
                Geometry::Rect {
                    size: Track::fixed(Vec2::new(120.0, 80.0)),
                    radius: Track::fixed(12.0),
                },
                (90.0, 70.0),
                Color::WHITE,
            ),
            dashed,
        )),
        Arc::new(outlined(
            shape(
                "trimmed",
                Geometry::Ellipse {
                    size: Track::fixed(Vec2::new(90.0, 90.0)),
                },
                (240.0, 70.0),
                Color::WHITE,
            ),
            trimmed,
        )),
        Arc::new(outlined(
            shape(
                "arrow",
                open_path(vec![pt(-60.0, 30.0), pt(0.0, -30.0), pt(60.0, 30.0)]),
                (385.0, 70.0),
                Color::WHITE,
            ),
            arrow,
        )),
        Arc::new(outlined(
            shape(
                "dotted",
                open_path(vec![pt(-90.0, 0.0), pt(90.0, 0.0)]),
                (130.0, 200.0),
                Color::WHITE,
            ),
            dotted,
        )),
        Arc::new(outlined(
            shape(
                "wavy",
                parametric("wave", 110.0, &[("cycles", 2.0)]),
                (360.0, 195.0),
                Color::WHITE,
            ),
            wavy,
        )),
    ];
    let req = RenderRequest {
        document: &doc,
        scene: &doc.root,
        time: 0.0,
        output: (480, 270),
    };
    let px = r.render_to_rgba8(&req, &mut Checker).unwrap();
    let img = Rgba8Image {
        width: 480,
        height: 270,
        pixels: px,
    };
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "strokes",
        &img,
        Tolerance::EXACT_ISH,
    );
}

fn decorated_scene() -> Document {
    use mz_model::content::{TextAlign, TextContent, TextStyle};
    use mz_model::paint::{Border, Glow, Shadow, Stroke, StrokeAlign};
    let mut doc = Document::new("decor", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.86, 0.87, 0.9, 1.0);
    let shadow = |off: (f32, f32), blur: f32, spread: f32| Shadow {
        color: Track::fixed(Color::rgba(0.0, 0.0, 0.0, 0.55)),
        offset: Track::fixed(Vec2::new(off.0, off.1)),
        blur: Track::fixed(blur),
        spread: Track::fixed(spread),
    };
    let border = |c: Color, w: f32, align: StrokeAlign, soft: f32| Border {
        color: Track::fixed(c),
        width: Track::fixed(w),
        align,
        softness: Track::fixed(soft),
    };
    let violet = Color::rgba(0.48, 0.42, 0.95, 1.0);
    // Card with a soft drop shadow.
    let mut card = shape(
        "card",
        Geometry::Rect {
            size: Track::fixed(Vec2::new(110.0, 70.0)),
            radius: Track::fixed(12.0),
        },
        (80.0, 70.0),
        Color::WHITE,
    );
    card.decorations.shadow = Some(shadow((6.0, 8.0), 14.0, 0.0));
    // Star with stacked outside borders and a hard spread shadow.
    let mut star = shape(
        "star",
        parametric("star", 90.0, &[("points", 5.0), ("inner", 0.45)]),
        (240.0, 75.0),
        Color::rgba(1.0, 0.8, 0.25, 1.0),
    );
    star.decorations.borders = vec![
        border(Color::WHITE, 4.0, StrokeAlign::Outside, 0.0),
        border(violet, 5.0, StrokeAlign::Outside, 0.0),
    ];
    star.decorations.shadow = Some(shadow((0.0, 0.0), 0.0, 3.0));
    // Glowing ring on a dark disc.
    let mut disc = shape(
        "disc",
        Geometry::Ellipse {
            size: Track::fixed(Vec2::new(90.0, 90.0)),
        },
        (395.0, 75.0),
        Color::rgba(0.1, 0.1, 0.14, 1.0),
    );
    disc.decorations.glow = Some(Glow {
        color: Track::fixed(Color::rgba(0.2, 0.9, 1.0, 1.0)),
        radius: Track::fixed(16.0),
        intensity: Track::fixed(1.6),
    });
    // Inside and outside strokes on the same rounded square shape.
    let mut inside = shape(
        "inside",
        Geometry::Rect {
            size: Track::fixed(Vec2::new(80.0, 80.0)),
            radius: Track::fixed(18.0),
        },
        (70.0, 200.0),
        Color::rgba(0.3, 0.75, 0.6, 1.0),
    );
    let mut st = Stroke::solid(Color::rgba(0.1, 0.25, 0.2, 1.0), 8.0);
    st.align = StrokeAlign::Inside;
    inside.decorations.stroke = Some(st);
    let mut outside = inside.clone();
    outside.id = Id::from_u128(77);
    outside.transform.position = Track::fixed(Vec3::new(180.0, 200.0, 0.0));
    if let Some(st) = &mut outside.decorations.stroke {
        st.align = StrokeAlign::Outside;
    }
    // Text with a soft inside border and a shadow.
    let mut style = TextStyle {
        size: Track::fixed(58.0),
        align: TextAlign::Center,
        ..Default::default()
    };
    style.font.weight = 900;
    let mut text = Element::new(
        "text",
        Lifespan::new(0, 2000),
        Content::Text(TextContent {
            text: "Glow".into(),
            style,
            fill: Fill::solid(Color::rgba(1.0, 0.35, 0.45, 1.0)),
            animators: Vec::new(),
        }),
    );
    text.transform.position = Track::fixed(Vec3::new(350.0, 200.0, 0.0));
    text.decorations.borders = vec![border(Color::WHITE, 3.0, StrokeAlign::Inside, 1.0)];
    text.decorations.shadow = Some(shadow((3.0, 4.0), 6.0, 0.0));
    doc.root.elements = vec![
        Arc::new(card),
        Arc::new(star),
        Arc::new(disc),
        Arc::new(inside),
        Arc::new(outside),
        Arc::new(text),
    ];
    doc
}

fn render_doc(r: &mut Renderer, doc: &Document, size: (u32, u32)) -> Rgba8Image {
    let req = RenderRequest {
        document: doc,
        scene: &doc.root,
        time: 0.0,
        output: size,
    };
    let px = r.render_to_rgba8(&req, &mut Checker).unwrap();
    Rgba8Image {
        width: size.0,
        height: size.1,
        pixels: px,
    }
}

#[test]
fn shadows_glows_borders_and_aligned_strokes() {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let doc = decorated_scene();
    let img = render_doc(&mut r, &doc, (480, 270));
    // The card's shadow darkens below-right of it, not above-left.
    let bg = img.get(5, 5);
    let below = img.get(80 + 30, 70 + 42);
    let above = img.get(80 - 30, 70 - 42);
    assert!(below[0] + 25 < bg[0], "{below:?} vs {bg:?}");
    assert!(above[0] + 5 >= bg[0], "{above:?} vs {bg:?}");
    // The glow lights up the background around the disc.
    let near = img.get(395 + 52, 75);
    assert!(near[2] > bg[2] && near[0] < bg[0], "{near:?}");
    // Inside stroke: dark at the inner edge; outside stroke: the fill reaches its own edge.
    assert!(img.get(70 - 37, 200)[1] < 100, "{:?}", img.get(33, 200));
    assert!(img.get(180 - 37, 200)[1] > 150, "{:?}", img.get(143, 200));
    assert!(img.get(180 - 43, 200)[1] < 100, "{:?}", img.get(137, 200));
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "decorations",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn decorations_match_across_output_resolutions() {
    // Preview renders smaller than export; effect sizes are in scene pixels, so a half-size
    // render must match the full-size one scaled down.
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let doc = decorated_scene();
    let small = render_doc(&mut r, &doc, (480, 270));
    let big = render_doc(&mut r, &doc, (960, 540));
    let down = Rgba8Image::from_fn(480, 270, |x, y| {
        let mut acc = [0u32; 4];
        for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1)] {
            let p = big.get(x * 2 + dx, y * 2 + dy);
            for c in 0..4 {
                acc[c] += p[c] as u32;
            }
        }
        acc.map(|v| ((v + 2) / 4) as u8)
    });
    let ssim = mz_testkit::ssim::mean_ssim(&small, &down);
    assert!(ssim > 0.97, "ssim {ssim}");
}

#[test]
fn drawing_strokes_markers_and_eraser() {
    use mz_model::content::{BrushPoint, BrushStroke, BrushTool, DrawingContent};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("draw", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.95, 0.95, 0.93, 1.0);
    let line = |tool: BrushTool, color: Color, width: f32, pts: Vec<(f32, f32, f32)>| BrushStroke {
        tool,
        color,
        width,
        points: pts
            .into_iter()
            .map(|(x, y, pressure)| BrushPoint { x, y, pressure })
            .collect(),
    };
    let wave = |y0: f32, amp: f32, pressure: &dyn Fn(f32) -> f32| {
        (0..=24)
            .map(|i| {
                let t = i as f32 / 24.0;
                (-180.0 + 360.0 * t, y0 + amp * (t * 12.0).sin(), pressure(t))
            })
            .collect::<Vec<_>>()
    };
    let strokes = vec![
        line(
            BrushTool::Pen,
            Color::rgba(0.1, 0.1, 0.15, 1.0),
            4.0,
            wave(-80.0, 12.0, &|_| 1.0),
        ),
        line(
            BrushTool::Brush,
            Color::rgba(0.48, 0.42, 0.95, 1.0),
            16.0,
            wave(-25.0, 16.0, &|t| (t * std::f32::consts::PI).sin()),
        ),
        // A marker that crosses itself: the crossing must not be darker.
        line(
            BrushTool::Marker,
            Color::rgba(1.0, 0.75, 0.0, 1.0),
            22.0,
            vec![
                (-150.0, 40.0, 1.0),
                (0.0, 90.0, 1.0),
                (150.0, 40.0, 1.0),
                (0.0, 40.0, 1.0),
                (-60.0, 90.0, 1.0),
            ],
        ),
        line(
            BrushTool::Pen,
            Color::rgba(0.9, 0.2, 0.3, 1.0),
            10.0,
            vec![(-170.0, 65.0, 1.0), (170.0, 65.0, 1.0)],
        ),
        // The eraser cuts a gap through the red line only (the background stays).
        line(
            BrushTool::Eraser,
            Color::WHITE,
            18.0,
            vec![(100.0, 30.0, 1.0), (100.0, 100.0, 1.0)],
        ),
    ];
    let mut el = Element::new(
        "drawing",
        Lifespan::new(0, 2000),
        Content::Drawing(DrawingContent { strokes }),
    );
    el.transform.position = Track::fixed(Vec3::new(240.0, 135.0, 0.0));
    doc.root.elements = vec![Arc::new(el)];
    let img = render_doc(&mut r, &doc, (480, 270));
    let bg = img.get(5, 5);
    // The eraser leaves the background, not a hole to transparent.
    assert_eq!(img.get(340, 200), bg);
    // The red line is intact away from the eraser.
    assert!(img.get(200, 200)[0] > 200 && img.get(200, 200)[1] < 100);
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "drawing",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn colour_emoji_and_fallback() {
    use mz_model::content::{TextAlign, TextContent, TextStyle};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("emoji", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.95, 0.95, 0.97, 1.0);
    let text = |s: &str, size: f32, at: (f32, f32)| {
        let mut style = TextStyle {
            size: Track::fixed(size),
            align: TextAlign::Center,
            ..Default::default()
        };
        style.font.weight = 700;
        let mut e = Element::new(
            "t",
            Lifespan::new(0, 2000),
            Content::Text(TextContent {
                text: s.into(),
                style,
                fill: Fill::solid(Color::rgba(0.1, 0.1, 0.15, 1.0)),
                animators: Vec::new(),
            }),
        );
        e.transform.position = Track::fixed(Vec3::new(at.0, at.1, 0.0));
        e
    };
    doc.root.elements = vec![
        Arc::new(text("Hi 👋🏽 party 🎉 ❤️", 36.0, (240.0, 60.0))),
        Arc::new(text("🦊🌈🍕🚀", 80.0, (240.0, 175.0))),
    ];
    let img = render_doc(&mut r, &doc, (480, 270));
    // Emoji are coloured: the fox row has strongly saturated pixels.
    let saturated = (100..380)
        .flat_map(|x| (140..215).map(move |y| (x, y)))
        .map(|(x, y)| img.get(x, y))
        .filter(|p| p[0].max(p[1]).max(p[2]) - p[0].min(p[1]).min(p[2]) > 120)
        .count();
    assert!(saturated > 2000, "{saturated}");
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "emoji",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn every_library_shape() {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("library", 640, 640, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.08, 0.08, 0.1, 1.0);
    let lib = mz_vector::shapes::LIBRARY;
    // A square grid with room for every shape.
    let cols = (lib.len() as f32).sqrt().ceil() as usize;
    let cell = 640 / cols as u32;
    let half = cell / 2;
    doc.root.elements = lib
        .iter()
        .enumerate()
        .map(|(i, def)| {
            let (col, row) = ((i % cols) as f32, (i / cols) as f32);
            let hue = i as f32 / lib.len() as f32;
            let c = Color::rgba(
                0.4 + 0.6 * hue,
                0.9 - 0.5 * hue,
                0.6 + 0.3 * (1.0 - hue),
                1.0,
            );
            let mut e = shape(
                def.id,
                parametric(def.id, cell as f32 * 0.75, &[]),
                (
                    half as f32 + col * cell as f32,
                    half as f32 + row * cell as f32,
                ),
                c,
            );
            // Open shapes (the line) only show their outline.
            e.decorations.stroke = Some(mz_model::paint::Stroke::solid(Color::WHITE, 3.0));
            Arc::new(e)
        })
        .collect();
    let img = render_doc(&mut r, &doc, (640, 640));
    // Every cell has some shape pixels.
    for (i, def) in lib.iter().enumerate() {
        let (cx, cy) = (
            half + (i % cols) as u32 * cell,
            half + (i / cols) as u32 * cell,
        );
        let r = cell * 3 / 8;
        let lit = (cx - r..cx + r)
            .step_by(2)
            .flat_map(|x| (cy - r..cy + r).step_by(2).map(move |y| (x, y)))
            .filter(|&(x, y)| img.get(x, y)[1] > 60)
            .count();
        assert!(lit > 20, "{} renders nothing", def.id);
    }
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "shape_library",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn stroke_caps_and_joins() {
    use mz_model::content::{Contour, PathPoint};
    use mz_model::paint::{LineCap, LineJoin, Stroke};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("caps", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.08, 0.08, 0.1, 1.0);
    let zigzag = |x: f32, y: f32, cap: LineCap, join: LineJoin| {
        let pt = |px: f32, py: f32| PathPoint {
            pos: Track::fixed(Vec2::new(px, py)),
            handle_in: None,
            handle_out: None,
        };
        let mut e = shape(
            "z",
            Geometry::Path {
                contours: vec![Contour {
                    closed: false,
                    hole: false,
                    points: vec![
                        pt(-50.0, 25.0),
                        pt(-15.0, -25.0),
                        pt(15.0, 25.0),
                        pt(50.0, -25.0),
                    ],
                }],
            },
            (x, y),
            Color::WHITE,
        );
        if let Content::Shape(s) = &mut e.content {
            s.fill = Fill::None;
        }
        let mut st = Stroke::solid(Color::rgba(1.0, 0.8, 0.25, 1.0), 14.0);
        st.cap = cap;
        st.join = join;
        e.decorations.stroke = Some(st);
        e
    };
    doc.root.elements = vec![
        Arc::new(zigzag(85.0, 75.0, LineCap::Butt, LineJoin::Miter)),
        Arc::new(zigzag(240.0, 75.0, LineCap::Round, LineJoin::Round)),
        Arc::new(zigzag(395.0, 75.0, LineCap::Square, LineJoin::Bevel)),
        Arc::new(zigzag(85.0, 195.0, LineCap::Round, LineJoin::Miter)),
        Arc::new(zigzag(240.0, 195.0, LineCap::Square, LineJoin::Round)),
        Arc::new(zigzag(395.0, 195.0, LineCap::Butt, LineJoin::Bevel)),
    ];
    let img = render_doc(&mut r, &doc, (480, 270));
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "stroke_caps_joins",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn text_alignment_options() {
    use mz_model::content::{TextAlign, TextContent, TextStyle};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("align", 480, 360, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.08, 0.08, 0.1, 1.0);
    let para = "Motion graphics on a phone, aligned four ways and wrapped to a box.";
    let block = |align: TextAlign, at: (f32, f32)| {
        let style = TextStyle {
            size: Track::fixed(15.0),
            align,
            wrap_width: Some(200.0),
            ..Default::default()
        };
        let mut e = Element::new(
            "t",
            Lifespan::new(0, 2000),
            Content::Text(TextContent {
                text: para.into(),
                style,
                fill: Fill::solid(Color::rgba(0.9, 0.9, 0.95, 1.0)),
                animators: Vec::new(),
            }),
        );
        e.transform.position = Track::fixed(Vec3::new(at.0, at.1, 0.0));
        e
    };
    // Guides show each block's 200 px box.
    let guide = |at: (f32, f32)| {
        let mut g = shape(
            "box",
            Geometry::Rect {
                size: Track::fixed(Vec2::new(200.0, 80.0)),
                radius: Track::fixed(0.0),
            },
            at,
            Color::rgba(0.2, 0.2, 0.26, 1.0),
        );
        g.transform.opacity = Track::fixed(0.6);
        g
    };
    let spots = [(125.0, 90.0), (355.0, 90.0), (125.0, 260.0), (355.0, 260.0)];
    let aligns = [
        TextAlign::Left,
        TextAlign::Center,
        TextAlign::Right,
        TextAlign::Justify,
    ];
    doc.root.elements = spots
        .iter()
        .map(|&s| Arc::new(guide(s)))
        .chain(
            aligns
                .iter()
                .zip(spots)
                .map(|(&a, s)| Arc::new(block(a, s))),
        )
        .collect();
    let img = render_doc(&mut r, &doc, (480, 360));
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "text_alignment",
        &img,
        Tolerance::EXACT_ISH,
    );
}

fn blend_backdrop(w: f32, h: f32) -> Element {
    use mz_model::paint::{Gradient, GradientKind, GradientStop};
    let mut bg = shape(
        "backdrop",
        Geometry::Rect {
            size: Track::fixed(Vec2::new(w, h)),
            radius: Track::fixed(0.0),
        },
        (w / 2.0, h / 2.0),
        Color::WHITE,
    );
    if let Content::Shape(s) = &mut bg.content {
        s.fill = Fill::Gradient(Gradient {
            kind: GradientKind::Linear,
            stops: vec![
                GradientStop {
                    at: 0.0,
                    color: Track::fixed(Color::rgba(0.05, 0.2, 0.6, 1.0)),
                },
                GradientStop {
                    at: 0.5,
                    color: Track::fixed(Color::rgba(0.9, 0.85, 0.3, 1.0)),
                },
                GradientStop {
                    at: 1.0,
                    color: Track::fixed(Color::rgba(0.85, 0.2, 0.3, 1.0)),
                },
            ],
            start: Track::fixed(Vec2::new(0.0, 0.0)),
            end: Track::fixed(Vec2::new(1.0, 1.0)),
        });
    }
    bg
}

#[test]
fn every_blend_mode() {
    use mz_model::paint::BlendMode;
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let (cols, cw, ch) = (6usize, 80.0f32, 60.0f32);
    let modes: Vec<BlendMode> = BlendMode::ALL
        .iter()
        .copied()
        .filter(|m| !matches!(m, BlendMode::Mask | BlendMode::Intersect))
        .collect();
    let rows = modes.len().div_ceil(cols);
    let (w, h) = (cols as f32 * cw, rows as f32 * ch);
    let mut doc = Document::new(
        "blend",
        w as u32,
        h as u32,
        FrameRate::FPS_30,
        2000,
        0,
        "test",
    );
    let mut els = vec![Arc::new(blend_backdrop(w, h))];
    for (i, mode) in modes.iter().enumerate() {
        let (cx, cy) = (
            (i % cols) as f32 * cw + cw / 2.0,
            (i / cols) as f32 * ch + ch / 2.0,
        );
        let mut e = shape(
            "blob",
            Geometry::Ellipse {
                size: Track::fixed(Vec2::new(46.0, 46.0)),
            },
            (cx, cy),
            Color::rgba(0.6, 0.3, 0.9, 1.0),
        );
        e.blend = *mode;
        els.push(Arc::new(e));
    }
    doc.root.elements = els;
    let img = render_doc(&mut r, &doc, (w as u32, h as u32));
    r.gpu.check_error("blend frame").unwrap();
    // Normal draws the colour as is; Difference against a dark-blue backdrop differs from it.
    let centre = |i: usize| {
        img.get(
            ((i % cols) as f32 * cw + cw / 2.0) as u32,
            ((i / cols) as f32 * ch + ch / 2.0) as u32,
        )
    };
    let normal = centre(0);
    assert!(
        (normal[0] as i32 - 153).abs() <= 2 && (normal[2] as i32 - 230).abs() <= 2,
        "{normal:?}"
    );
    let diff = modes
        .iter()
        .position(|m| *m == BlendMode::Difference)
        .unwrap();
    assert_ne!(centre(diff), normal);
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "blend_modes",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn mask_and_intersect_clear_outside_the_layer() {
    use mz_model::paint::BlendMode;
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    for mode in [BlendMode::Mask, BlendMode::Intersect] {
        let mut doc = Document::new("mask", 200, 100, FrameRate::FPS_30, 2000, 0, "test");
        doc.root.background = Color::TRANSPARENT;
        let mut m = shape(
            "m",
            Geometry::Ellipse {
                size: Track::fixed(Vec2::new(60.0, 60.0)),
            },
            (100.0, 50.0),
            Color::rgba(1.0, 0.0, 0.0, 1.0),
        );
        m.blend = mode;
        doc.root.elements = vec![Arc::new(blend_backdrop(200.0, 100.0)), Arc::new(m)];
        let img = render_doc(&mut r, &doc, (200, 100));
        assert_eq!(img.get(10, 10)[3], 0, "{mode:?} clears outside");
        let inside = img.get(100, 50);
        assert_eq!(inside[3], 255, "{mode:?} keeps inside");
        // Mask keeps the backdrop's colour; intersect keeps the layer's (red).
        if mode == BlendMode::Mask {
            assert!(inside[0] < 250 || inside[1] > 10, "{inside:?}");
        } else {
            assert!(inside[0] > 240 && inside[1] < 10, "{inside:?}");
        }
    }
}

#[test]
fn clipping_masks_and_adjustment_layers() {
    use mz_model::content::{TextAlign, TextContent, TextStyle};
    use mz_model::effect::{EffectInstance, Param};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("clip", 320, 180, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.15, 0.15, 0.2, 1.0);
    // Base circle on the left; stripes clipped to it; a second clipped layer stacks on the base.
    let base = shape(
        "base",
        Geometry::Ellipse {
            size: Track::fixed(Vec2::new(110.0, 110.0)),
        },
        (90.0, 90.0),
        Color::rgba(0.2, 0.5, 1.0, 1.0),
    );
    let mut stripes = shape(
        "stripes",
        Geometry::Rect {
            size: Track::fixed(Vec2::new(200.0, 30.0)),
            radius: Track::fixed(0.0),
        },
        (90.0, 70.0),
        Color::rgba(1.0, 0.85, 0.2, 1.0),
    );
    stripes.clip_to_below = true;
    let mut dot = shape(
        "dot",
        Geometry::Ellipse {
            size: Track::fixed(Vec2::new(60.0, 60.0)),
        },
        (140.0, 130.0),
        Color::rgba(1.0, 0.3, 0.4, 1.0),
    );
    dot.clip_to_below = true;
    // Right side: a square, then an adjustment layer inverting everything below it, then text
    // above the adjustment that stays untouched.
    let square = shape(
        "square",
        Geometry::Rect {
            size: Track::fixed(Vec2::new(90.0, 90.0)),
            radius: Track::fixed(10.0),
        },
        (240.0, 90.0),
        Color::rgba(0.2, 0.8, 0.4, 1.0),
    );
    let mut adjust = Element::new("invert", Lifespan::new(0, 2000), Content::Adjustment);
    adjust.effects =
        vec![EffectInstance::new("color.invert").with("amount", Param::Float(Track::fixed(1.0)))];
    let mut label = Element::new(
        "label",
        Lifespan::new(0, 2000),
        Content::Text(TextContent {
            text: "above".into(),
            style: TextStyle {
                size: Track::fixed(20.0),
                align: TextAlign::Center,
                ..Default::default()
            },
            fill: Fill::solid(Color::WHITE),
            animators: Vec::new(),
        }),
    );
    label.transform.position = Track::fixed(Vec3::new(240.0, 160.0, 0.0));
    doc.root.elements = vec![
        Arc::new(base),
        Arc::new(stripes),
        Arc::new(dot),
        Arc::new(square),
        Arc::new(adjust),
        Arc::new(label),
    ];
    let img = render_doc(&mut r, &doc, (320, 180));
    // Everything below the adjustment is inverted: the yellow stripe reads blue inside the
    // circle it is clipped to.
    let inside = img.get(90, 70);
    let outside = img.get(180, 70); // the stripe would reach here without the clip
    assert!(inside[2] > 150 && inside[0] < 100, "{inside:?}");
    // Outside the circle: the inverted background (light), not an inverted stripe (blue).
    assert!(outside[0] > 180 && outside[1] > 180, "{outside:?}");
    // The text above the adjustment stays white.
    assert!(img
        .pixels
        .chunks_exact(4)
        .any(|p| p == [255, 255, 255, 255]));
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "clip_and_adjust",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn time_effects_echo_and_hold_frames() {
    use mz_model::effect::{EffectInstance, Param};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let moving = |effect: EffectInstance| {
        let mut doc = Document::new("time", 320, 120, FrameRate::FPS_30, 2000, 0, "test");
        doc.root.background = Color::rgba(0.1, 0.1, 0.12, 1.0);
        let mut e = shape(
            "ball",
            Geometry::Ellipse {
                size: Track::fixed(Vec2::new(30.0, 30.0)),
            },
            (0.0, 60.0),
            Color::rgba(1.0, 0.8, 0.25, 1.0),
        );
        // 20 px → 300 px over the 2 s clip.
        e.transform.position = Track::keyed(vec![
            Keyframe::new(0.0, Vec3::new(20.0, 60.0, 0.0)),
            Keyframe::new(1.0, Vec3::new(300.0, 60.0, 0.0)),
        ]);
        e.effects = vec![effect];
        doc.root.elements = vec![Arc::new(e)];
        doc
    };
    let at = |r: &mut Renderer, doc: &Document, t: f64| {
        let req = RenderRequest {
            document: doc,
            scene: &doc.root,
            time: t,
            output: (320, 120),
        };
        let px = r.render_to_rgba8(&req, &mut Checker).unwrap();
        Rgba8Image {
            width: 320,
            height: 120,
            pixels: px,
        }
    };
    let echo = EffectInstance::new("time.echo")
        .with("count", Param::Int(4))
        .with("delay", Param::Float(Track::fixed(100.0)))
        .with("decay", Param::Float(Track::fixed(0.6)));
    let img = at(&mut r, &moving(echo), 1000.0);
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "time_echo",
        &img,
        Tolerance::EXACT_ISH,
    );
    // The ball sits at x = 160 now; fainter copies trail behind it (14 px per 100 ms).
    let lit = |x: u32| img.get(x, 60)[0] as i32;
    assert!(lit(160) > 230, "{}", lit(160));
    assert!(
        lit(132) > 60 && lit(132) < lit(160),
        "{} {}",
        lit(132),
        lit(160)
    );
    assert!(lit(100) < 60, "nothing before the oldest echo");
    // Posterize time at 2 fps: 0.3 s and 0.45 s show the same frame (held from 0 s).
    let doc =
        moving(EffectInstance::new("time.posterize").with("fps", Param::Float(Track::fixed(2.0))));
    let a = at(&mut r, &doc, 300.0);
    let b = at(&mut r, &doc, 450.0);
    assert_eq!(a.pixels, b.pixels);
    assert!(a.get(20, 60)[0] > 230, "held at the start position");
}

#[test]
fn nested_scenes_in_every_precompose_mode() {
    use mz_model::content::{GroupContent, Precompose, Retime};
    use mz_model::paint::BlendMode;
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    // The nested scene: a moving bar and a multiplying circle, on a transparent canvas.
    let nested = |w: u32, h: u32| {
        let mut s = Scene::new(w, h, FrameRate::FPS_30, 2000);
        s.background = Color::rgba(0.2, 0.2, 0.25, 0.0);
        let (fw, fh) = (w as f32, h as f32);
        let mut bar = shape(
            "bar",
            Geometry::Rect {
                size: Track::fixed(Vec2::new(fw * 0.2, fh * 0.8)),
                radius: Track::fixed(0.0),
            },
            (0.0, fh / 2.0),
            Color::rgba(1.0, 0.8, 0.25, 1.0),
        );
        bar.transform.position = Track::keyed(vec![
            Keyframe::new(0.0, Vec3::new(fw * 0.15, fh / 2.0, 0.0)),
            Keyframe::new(1.0, Vec3::new(fw * 0.85, fh / 2.0, 0.0)),
        ]);
        let mut dot = shape(
            "dot",
            Geometry::Ellipse {
                size: Track::fixed(Vec2::new(fh * 0.7, fh * 0.7)),
            },
            (fw / 2.0, fh / 2.0),
            Color::rgba(0.3, 0.6, 1.0, 1.0),
        );
        dot.blend = BlendMode::Multiply;
        s.elements = vec![Arc::new(bar), Arc::new(dot)];
        Arc::new(s)
    };
    let group = |name: &str, scene: Arc<Scene>, precompose: Precompose, at: (f32, f32)| {
        let mut e = Element::new(
            name,
            Lifespan::new(0, 2000),
            Content::Group(GroupContent {
                scene,
                precompose,
                retime: Retime::default(),
                timing: ClipTiming::default(),
                show_background: false,
            }),
        );
        e.transform.position = Track::fixed(Vec3::new(at.0, at.1, 0.0));
        e
    };
    let mut doc = Document::new("groups", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.9, 0.9, 0.85, 1.0);
    // Stripes behind the groups show whether the multiply blend reaches outside the group.
    let mut els: Vec<Arc<Element>> = (0..6)
        .map(|i| {
            Arc::new(shape(
                "stripe",
                Geometry::Rect {
                    size: Track::fixed(Vec2::new(480.0, 18.0)),
                    radius: Track::fixed(0.0),
                },
                (240.0, 20.0 + i as f32 * 45.0),
                Color::rgba(0.9, 0.3, 0.4, 1.0),
            ))
        })
        .collect();
    els.push(Arc::new(group(
        "off",
        nested(140, 90),
        Precompose::Off,
        (85.0, 70.0),
    )));
    els.push(Arc::new(group(
        "dynamic",
        nested(140, 90),
        Precompose::Dynamic,
        (240.0, 70.0),
    )));
    // Fixed: a quarter-size canvas scaled up 2×, so it shows coarser edges.
    let mut fixed = group("fixed", nested(70, 45), Precompose::Fixed, (395.0, 70.0));
    fixed.transform.scale = Track::fixed(Vec2::new(2.0, 2.0));
    els.push(Arc::new(fixed));
    // Two levels deep: a group whose scene holds a group.
    let mut outer = Scene::new(200, 110, FrameRate::FPS_30, 2000);
    outer.background = Color::TRANSPARENT;
    outer.elements = vec![Arc::new(group(
        "inner",
        nested(140, 90),
        Precompose::Dynamic,
        (100.0, 55.0),
    ))];
    let mut deep = group("deep", Arc::new(outer), Precompose::Dynamic, (240.0, 200.0));
    deep.transform.rotation = Track::fixed(-8.0);
    els.push(Arc::new(deep));
    doc.root.elements = els;
    let req = RenderRequest {
        document: &doc,
        scene: &doc.root,
        time: 1000.0,
        output: (480, 270),
    };
    let px = r.render_to_rgba8(&req, &mut Checker).unwrap();
    r.gpu.check_error("groups").unwrap();
    let img = Rgba8Image {
        width: 480,
        height: 270,
        pixels: px,
    };
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "groups",
        &img,
        Tolerance::EXACT_ISH,
    );
    // Passthrough multiplies the circle into the stripe below it (dark); an isolated group
    // multiplies onto its own transparent canvas, so the circle shows its own blue.
    let off_stripe = img.get(62, 65);
    let dyn_stripe = img.get(217, 65);
    assert!(off_stripe[2] < 120, "{off_stripe:?}");
    assert!(dyn_stripe[2] > 200 && dyn_stripe[0] < 120, "{dyn_stripe:?}");
}

#[test]
fn text_animators_by_character_and_word() {
    use mz_model::content::{TextAlign, TextContent, TextStyle};
    use mz_model::text_animator::{
        RangeSelector, SelectorShape, TextAnimator, TextAnimatorProps, TextUnit,
    };
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("animators", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.08, 0.08, 0.1, 1.0);
    let text = |s: &str, at: (f32, f32), animators: Vec<TextAnimator>| {
        let mut style = TextStyle {
            size: Track::fixed(40.0),
            align: TextAlign::Center,
            ..Default::default()
        };
        style.font.weight = 800;
        let mut e = Element::new(
            "t",
            Lifespan::new(0, 2000),
            Content::Text(TextContent {
                text: s.into(),
                style,
                fill: Fill::solid(Color::WHITE),
                animators,
            }),
        );
        e.transform.position = Track::fixed(Vec3::new(at.0, at.1, 0.0));
        e
    };
    // Typewriter: characters past 60 % are hidden (the next one half visible).
    let typewriter = TextAnimator {
        selector: RangeSelector {
            start: Track::fixed(0.62),
            end: Track::fixed(1.0),
            ..Default::default()
        },
        props: TextAnimatorProps {
            opacity: Some(Track::fixed(0.0)),
            ..Default::default()
        },
        ..Default::default()
    };
    // Wave: a triangle bump lifts, enlarges, tilts and recolours the middle letters.
    let wave = TextAnimator {
        selector: RangeSelector {
            start: Track::fixed(0.2),
            end: Track::fixed(0.8),
            shape: SelectorShape::Triangle,
            ..Default::default()
        },
        props: TextAnimatorProps {
            position: Some(Track::fixed(Vec2::new(0.0, -28.0))),
            scale: Some(Track::fixed(1.5)),
            rotation: Some(Track::fixed(-12.0)),
            fill: Some(Track::fixed(Color::rgba(1.0, 0.8, 0.25, 1.0))),
            ..Default::default()
        },
        ..Default::default()
    };
    // Words: the first of three words grows and turns violet.
    let first_word = TextAnimator {
        selector: RangeSelector {
            end: Track::fixed(0.34),
            unit: TextUnit::Words,
            ..Default::default()
        },
        props: TextAnimatorProps {
            scale: Some(Track::fixed(1.3)),
            fill: Some(Track::fixed(Color::rgba(0.55, 0.45, 1.0, 1.0))),
            ..Default::default()
        },
        ..Default::default()
    };
    doc.root.elements = vec![
        Arc::new(text("TYPEWRITER", (240.0, 55.0), vec![typewriter])),
        Arc::new(text("motionZ wave", (240.0, 145.0), vec![wave])),
        Arc::new(text("one two three", (240.0, 225.0), vec![first_word])),
    ];
    let img = render_doc(&mut r, &doc, (480, 270));
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "text_animators",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn camera_perspective_fog_and_focus() {
    use mz_model::content::{CameraSettings, Focus, Fog};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("camera", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.1, 0.12, 0.16, 1.0);
    let card = |name: &str, at: Vec3, tilt: Vec2, color: Color| {
        let mut e = shape(
            name,
            Geometry::Rect {
                size: Track::fixed(Vec2::new(120.0, 80.0)),
                radius: Track::fixed(10.0),
            },
            (0.0, 0.0),
            color,
        );
        e.transform.position = Track::fixed(at);
        e.transform.tilt = Track::fixed(tilt);
        e
    };
    // A floor tilted away, receding into fog.
    let mut floor = shape(
        "floor",
        Geometry::Rect {
            size: Track::fixed(Vec2::new(520.0, 900.0)),
            radius: Track::fixed(0.0),
        },
        (0.0, 0.0),
        Color::rgba(0.35, 0.55, 0.4, 1.0),
    );
    floor.transform.position = Track::fixed(Vec3::new(240.0, 220.0, 400.0));
    floor.transform.tilt = Track::fixed(Vec2::new(-80.0, 0.0));
    let mut camera = Element::new(
        "camera",
        Lifespan::new(0, 2000),
        Content::Camera(CameraSettings {
            fog: Some(Fog {
                color: Track::fixed(Color::rgba(0.1, 0.12, 0.16, 1.0)),
                near: Track::fixed(0.0),
                far: Track::fixed(1400.0),
            }),
            focus: Some(Focus {
                distance: Track::fixed(0.0),
                depth: Track::fixed(100.0),
                strength: Track::fixed(1.0),
            }),
            ..Default::default()
        }),
    );
    camera.transform.position = Track::fixed(Vec3::new(240.0, 135.0, 0.0));
    camera.transform.tilt = Track::fixed(Vec2::new(-6.0, 0.0));
    // Listed nearest first: depth sorting must still draw the far cards behind.
    doc.root.elements = vec![
        Arc::new(camera),
        Arc::new(card(
            "near",
            Vec3::new(150.0, 150.0, 0.0),
            Vec2::new(0.0, 35.0),
            Color::rgba(1.0, 0.8, 0.25, 1.0),
        )),
        Arc::new(card(
            "mid",
            Vec3::new(260.0, 130.0, 300.0),
            Vec2::new(0.0, -30.0),
            Color::rgba(0.3, 0.6, 1.0, 1.0),
        )),
        Arc::new(card(
            "far",
            Vec3::new(380.0, 110.0, 700.0),
            Vec2::ZERO,
            Color::rgba(0.9, 0.3, 0.4, 1.0),
        )),
        Arc::new(floor),
    ];
    let img = render_doc(&mut r, &doc, (480, 270));
    r.gpu.check_error("camera").unwrap();
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "camera",
        &img,
        Tolerance::EXACT_ISH,
    );
}

#[test]
fn fixed_groups_reuse_their_image_until_the_scene_or_time_changes() {
    use mz_gpu::Format;
    use mz_model::content::{GroupContent, Precompose, Retime};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut inner = Scene::new(100, 100, FrameRate::FPS_30, 2000);
    inner.elements = (0..5)
        .map(|i| {
            Arc::new(shape(
                "dot",
                Geometry::Ellipse {
                    size: Track::fixed(Vec2::new(20.0, 20.0)),
                },
                (10.0 + i as f32 * 20.0, 50.0),
                Color::WHITE,
            ))
        })
        .collect();
    let group = |scene: Scene| {
        let mut e = Element::new(
            "g",
            Lifespan::new(0, 2000),
            Content::Group(GroupContent {
                scene: Arc::new(scene),
                precompose: Precompose::Fixed,
                retime: Retime::default(),
                timing: ClipTiming::default(),
                show_background: false,
            }),
        );
        e.transform.position = Track::fixed(Vec3::new(100.0, 100.0, 0.0));
        e
    };
    let mut doc = Document::new("cache", 200, 200, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.elements = vec![Arc::new(group(inner.clone()))];
    let target = r.gpu.create_target(200, 200, Format::Rgba8).unwrap();
    let frame = |r: &mut Renderer, doc: &Document, time: f64| {
        let req = RenderRequest {
            document: doc,
            scene: &doc.root,
            time,
            output: (200, 200),
        };
        let stats = r.render(&req, Some(&target), &mut Checker).unwrap();
        (stats.layers_drawn, r.gpu.read_rgba8(&target).unwrap())
    };
    let (first, px1) = frame(&mut r, &doc, 500.0);
    let (again, px2) = frame(&mut r, &doc, 500.0);
    assert!(
        again < first,
        "{again} vs {first}: the group image is reused"
    );
    assert_eq!(px1, px2);
    let (later, _) = frame(&mut r, &doc, 600.0);
    assert_eq!(later, first, "a new time redraws");
    // An edit replaces the scene: the dots go red and the image follows.
    let mut edited = inner;
    for e in &mut edited.elements {
        if let Content::Shape(s) = &mut Arc::make_mut(e).content {
            s.fill = Fill::solid(Color::rgba(1.0, 0.0, 0.0, 1.0));
        }
    }
    doc.root.elements = vec![Arc::new(group(edited))];
    let (_, px3) = frame(&mut r, &doc, 600.0);
    let at = (100 * 200 + 100) * 4;
    assert_eq!(&px3[at..at + 3], &[255, 0, 0]);
    r.gpu.delete_target(target);
}

#[test]
fn morph_follow_and_shake() {
    use mz_model::content::ShapeContent;
    use mz_model::{Modifier, PathFollow};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut doc = Document::new("builtins", 480, 270, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.1, 0.1, 0.13, 1.0);
    let star = || {
        let mut params = std::collections::BTreeMap::new();
        params.insert(
            "size".to_owned(),
            Param::Vec2(Track::fixed(Vec2::new(90.0, 90.0))),
        );
        Geometry::Parametric {
            shape: "star".into(),
            params,
        }
    };
    let circle = || Geometry::Ellipse {
        size: Track::fixed(Vec2::new(70.0, 70.0)),
    };
    // A star becoming a circle, in four steps.
    let mut els: Vec<Arc<Element>> = (0..4)
        .map(|i| {
            Arc::new(shape(
                "morph",
                Geometry::Morph {
                    from: Box::new(star()),
                    to: Box::new(circle()),
                    amount: Track::fixed(i as f32 / 3.0),
                },
                (70.0 + i as f32 * 110.0, 70.0),
                Color::rgba(1.0, 0.8, 0.25, 1.0),
            ))
        })
        .collect();
    // Three arrows riding a circular outline, turned along it.
    let mut ring = Element::new(
        "ring",
        Lifespan::new(0, 2000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Ellipse {
                size: Track::fixed(Vec2::new(150.0, 150.0)),
            },
            fill: Fill::None,
        }),
    );
    ring.transform.position = Track::fixed(Vec3::new(140.0, 190.0, 0.0));
    ring.decorations.stroke = Some(mz_model::paint::Stroke::solid(
        Color::rgba(0.4, 0.4, 0.5, 1.0),
        2.0,
    ));
    let ring_id = ring.id;
    els.push(Arc::new(ring));
    for i in 0..3 {
        let mut arrow = shape(
            "arrow",
            Geometry::Rect {
                size: Track::fixed(Vec2::new(26.0, 10.0)),
                radius: Track::fixed(2.0),
            },
            (0.0, 0.0),
            Color::rgba(0.3, 0.7, 1.0, 1.0),
        );
        arrow.follow = Some(PathFollow {
            path: ring_id,
            progress: Track::fixed(i as f32 / 3.0),
            orient: true,
        });
        els.push(Arc::new(arrow));
    }
    // A square under a constant shake (one jolt of it, for the golden).
    let mut shaken = shape(
        "shake",
        Geometry::Rect {
            size: Track::fixed(Vec2::new(60.0, 60.0)),
            radius: Track::fixed(0.0),
        },
        (360.0, 190.0),
        Color::rgba(0.9, 0.3, 0.4, 1.0),
    );
    shaken.transform.rotation = Track::fixed(0.0).with_modifier(Modifier::Shake {
        amplitude: Vec4::new(25.0, 0.0, 0.0, 0.0),
        frequency: 9.0,
        settle: 0.0,
        seed: 4,
    });
    els.push(Arc::new(shaken));
    doc.root.elements = els;
    // 0.3 s in, so the shake has moved.
    let req = RenderRequest {
        document: &doc,
        scene: &doc.root,
        time: 300.0,
        output: (480, 270),
    };
    let img = Rgba8Image {
        width: 480,
        height: 270,
        pixels: r.render_to_rgba8(&req, &mut Checker).unwrap(),
    };
    assert_golden(
        Path::new(env!("CARGO_MANIFEST_DIR")),
        "host",
        "builtins",
        &img,
        Tolerance::EXACT_ISH,
    );
}
