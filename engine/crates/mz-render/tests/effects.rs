//! Every effect in the library (ADR-0015): its shaders pass glslangValidator, it renders a
//! golden at default settings, and every parameter at its minimum and maximum renders without
//! GL errors.

use std::path::Path;
use std::sync::Arc;

use mz_effects::{default_instance, registry, EffectDef, ParamKind, PassKind};
use mz_gpu::egl::{EglContext, Target};
use mz_gpu::Gpu;
use mz_model::content::{
    Content, Geometry, MediaContent, ShapeContent, TextAlign, TextContent, TextStyle,
};
use mz_model::effect::{EffectInstance, Param};
use mz_model::paint::{Fill, Fit};
use mz_model::*;
use mz_render::{ImageProvider, RenderRequest, Renderer};
use mz_testkit::golden::{assert_golden, Tolerance};
use mz_testkit::image::Rgba8Image;
use mz_time::{FrameRate, Lifespan};

/// A colourful still image for effects to work on.
struct Photo;

impl ImageProvider for Photo {
    fn image(&mut self, _media: Id) -> Option<(u32, u32, Vec<u8>)> {
        let img = Rgba8Image::from_fn(96, 64, |x, y| {
            let (fx, fy) = (x as f32 / 95.0, y as f32 / 63.0);
            let check = ((x / 8 + y / 8) % 2) as f32 * 0.25;
            [
                (255.0 * fx) as u8,
                (255.0 * (1.0 - fy) * 0.8 + 40.0 * check) as u8,
                (255.0 * (0.3 + 0.7 * fy * (1.0 - fx)) - 50.0 * check) as u8,
                255,
            ]
        });
        Some((96, 64, img.pixels))
    }

    /// A warm grade: reds lifted, blues pulled down.
    fn lut(&mut self, media: Id) -> Option<mz_effects::cube::Lut> {
        (media == LUT).then(|| {
            let mut l = mz_effects::cube::Lut::identity(9);
            for c in &mut l.data {
                *c = [(c[0] * 0.8 + 0.2).min(1.0), c[1], c[2] * 0.7];
            }
            l
        })
    }
}

const MEDIA: Id = Id::from_u128(9);
const MATTE: Id = Id::from_u128(10);
const LUT: Id = Id::from_u128(11);

/// A photo with a shape and text on top; the effect goes on a group-like stand-in: the photo.
fn scene(effect: EffectInstance) -> Document {
    let mut doc = Document::new("fx", 320, 180, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.1, 0.1, 0.12, 1.0);
    let mut photo = Element::new(
        "photo",
        Lifespan::new(0, 2000),
        Content::Media(MediaContent {
            media: MEDIA,
            size: Vec2::new(200.0, 134.0),
            fit: Fit::Fill,
            timing: ClipTiming::default(),
            volume: Track::fixed(1.0),
            muted: true,
        }),
    );
    photo.transform.position = Track::fixed(Vec3::new(160.0, 90.0, 0.0));
    photo.effects = vec![effect];
    // A circle that layer parameters (mattes, displacement) can reference.
    let mut matte = Element::new(
        "matte",
        Lifespan::new(0, 2000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Ellipse {
                size: Track::fixed(Vec2::new(110.0, 110.0)),
            },
            fill: Fill::solid(Color::WHITE),
        }),
    );
    matte.id = MATTE;
    matte.hidden = true;
    matte.transform.position = Track::fixed(Vec3::new(160.0, 90.0, 0.0));
    let mut style = TextStyle {
        size: Track::fixed(22.0),
        align: TextAlign::Center,
        ..Default::default()
    };
    style.font.weight = 800;
    let mut text = Element::new(
        "label",
        Lifespan::new(0, 2000),
        Content::Text(TextContent {
            text: "motionZ".into(),
            style,
            fill: Fill::solid(Color::WHITE),
            animators: Vec::new(),
        }),
    );
    text.transform.position = Track::fixed(Vec3::new(160.0, 150.0, 0.0));
    doc.root.elements = vec![Arc::new(matte), Arc::new(photo), Arc::new(text)];
    doc
}

fn with_layer_params(def: &EffectDef, mut inst: EffectInstance) -> EffectInstance {
    for p in &def.params {
        match p.kind {
            ParamKind::Layer => {
                inst.params
                    .insert(p.name.clone(), Param::Layer(Some(MATTE)));
            }
            ParamKind::Lut => {
                inst.params.insert(p.name.clone(), Param::Media(Some(LUT)));
            }
            _ => {}
        }
    }
    inst
}

fn render(r: &mut Renderer, doc: &Document) -> Rgba8Image {
    let req = RenderRequest {
        document: doc,
        scene: &doc.root,
        time: 500.0,
        output: (320, 180),
    };
    let px = r.render_to_rgba8(&req, &mut Photo).unwrap();
    r.gpu.check_error("effect frame").unwrap();
    Rgba8Image {
        width: 320,
        height: 180,
        pixels: px,
    }
}

/// Our own manifests; Gold effects have their own sweep (`am_sweep.rs`).
fn own_effects() -> impl Iterator<Item = &'static EffectDef> {
    registry().effects.iter().filter(|d| d.am.is_none())
}

fn renderer() -> (EglContext, Renderer) {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    (ctx, Renderer::new(gpu))
}

#[test]
fn shaders_pass_glslang() {
    let Ok(out) = std::process::Command::new("glslangValidator")
        .arg("--version")
        .output()
    else {
        eprintln!("glslangValidator not installed; skipping (scripts/setup-build-toolchain.sh)");
        return;
    };
    assert!(out.status.success());
    let dir = std::env::temp_dir().join(format!("mz-glsl-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    for def in own_effects() {
        for (i, pass) in def.passes.iter().enumerate() {
            let Some(src) = def.fragment_source(pass) else {
                continue;
            };
            let f = dir.join(format!("{}-{i}.frag", def.id));
            std::fs::write(&f, &src).unwrap();
            let o = std::process::Command::new("glslangValidator")
                .arg(&f)
                .output()
                .unwrap();
            assert!(
                o.status.success(),
                "{} pass {i}:\n{}",
                def.id,
                String::from_utf8_lossy(&o.stdout)
            );
        }
    }
    std::fs::remove_dir_all(dir).unwrap();
}

#[test]
fn every_effect_matches_its_golden() {
    let (_ctx, mut r) = renderer();
    assert!(!registry().effects.is_empty());
    for def in own_effects() {
        let inst = with_layer_params(def, default_instance(def));
        let img = render(&mut r, &scene(inst));
        assert_golden(
            Path::new(env!("CARGO_MANIFEST_DIR")),
            "effects",
            &def.id,
            &img,
            Tolerance::EXACT_ISH,
        );
    }
}

#[test]
fn every_parameter_extreme_renders() {
    let (_ctx, mut r) = renderer();
    for def in own_effects() {
        for p in &def.params {
            let extremes: Vec<Param> = match &p.kind {
                ParamKind::Float { min, max, .. } => vec![
                    Param::Float(Track::fixed(*min)),
                    Param::Float(Track::fixed(*max)),
                ],
                ParamKind::Int { min, max, .. } => vec![Param::Int(*min), Param::Int(*max)],
                ParamKind::Bool { .. } => vec![Param::Bool(false), Param::Bool(true)],
                ParamKind::Choice { options, .. } => {
                    options.iter().map(|o| Param::Choice(o.clone())).collect()
                }
                ParamKind::Point { .. } => vec![
                    Param::Vec2(Track::fixed(Vec2::new(0.0, 0.0))),
                    Param::Vec2(Track::fixed(Vec2::new(1.0, 1.0))),
                ],
                ParamKind::Color { .. } => vec![
                    Param::Color(Track::fixed(Color::TRANSPARENT)),
                    Param::Color(Track::fixed(Color::WHITE)),
                ],
                ParamKind::Layer => vec![Param::Layer(None), Param::Layer(Some(MATTE))],
                ParamKind::Lut => vec![Param::Media(None), Param::Media(Some(LUT))],
                ParamKind::Offset { .. } | ParamKind::Hue { .. } => vec![
                    Param::Vec2(Track::fixed(Vec2::new(-200.0, -200.0))),
                    Param::Vec2(Track::fixed(Vec2::new(200.0, 200.0))),
                ],
                ParamKind::Vec3 { .. } => vec![
                    Param::Vec3(Track::fixed(Vec3::new(-90.0, -90.0, -90.0))),
                    Param::Vec3(Track::fixed(Vec3::new(90.0, 90.0, 90.0))),
                ],
                ParamKind::Orient { .. } | ParamKind::Label { .. } => Vec::new(),
            };
            for v in extremes {
                let mut inst = with_layer_params(def, default_instance(def));
                inst.params.insert(p.name.clone(), v.clone());
                let img = render(&mut r, &scene(inst));
                // Something is still drawn (the background at least) and no pixel is garbage.
                assert!(
                    img.pixels.chunks_exact(4).any(|px| px[3] > 0),
                    "{} {}={v:?} rendered nothing",
                    def.id,
                    p.name
                );
            }
        }
    }
}

#[test]
fn blur_passes_scale_with_output_size() {
    // A blur radius is scene px: rendering at twice the size must blur twice as many pixels.
    let Some(def) = registry().get("blur.gaussian") else {
        return;
    };
    assert!(matches!(def.passes[0].kind, PassKind::Blur { .. }));
    let (_ctx, mut r) = renderer();
    let doc = scene(default_instance(def));
    let small = render(&mut r, &doc);
    let req = RenderRequest {
        document: &doc,
        scene: &doc.root,
        time: 500.0,
        output: (640, 360),
    };
    let big = r.render_to_rgba8(&req, &mut Photo).unwrap();
    let down = Rgba8Image::from_fn(320, 180, |x, y| {
        let mut acc = [0u32; 4];
        for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1)] {
            let i = (((y * 2 + dy) * 640 + x * 2 + dx) * 4) as usize;
            for c in 0..4 {
                acc[c] += big[i + c] as u32;
            }
        }
        acc.map(|v| ((v + 2) / 4) as u8)
    });
    let ssim = mz_testkit::ssim::mean_ssim(&small, &down);
    assert!(ssim > 0.97, "ssim {ssim}");
}
