//! Renders every Gold effect (ADR-0024) on a test card and records what goes wrong: shaders
//! the driver rejects, broken pixels, effects that draw nothing or change nothing. Known issues
//! live in `engine/effects/gm/known-issues.txt`; the test fails on anything new and on fixed
//! entries that can be removed. `MZ_SWEEP_WRITE=1` rewrites the file; `MZ_SWEEP_ONLY=<substring>`
//! limits the run to matching ids; `MZ_SWEEP_PNG=<dir>` also writes each frame there (contact
//! sheets: `tools/effects/sheets.py`).
//!
//! `effect_cost` (ignored; run with `--ignored`) times each effect at 540×960 and rewrites
//! `engine/effects/gm/cost.json`, the milliseconds an effect adds to a frame on this machine.
//!
//! Effects without a shader (Gold's native ones) go on the kind of layer they are made for: a
//! text layer for text effects, a stroked shape for stroke and path effects, a freehand drawing
//! for drawing effects, and a child of a turned, scaled parent for parenting effects.

use std::collections::BTreeMap;
use std::path::Path;
use std::sync::Arc;

use mz_effects::{default_instance, registry};
use mz_gpu::egl::{EglContext, Target};
use mz_gpu::Gpu;
use mz_model::content::{
    BrushPoint, BrushStroke, BrushTool, Content, DrawingContent, Geometry, MediaContent,
    ShapeContent, TextContent, TextStyle,
};
use mz_model::effect::EffectInstance;
use mz_model::paint::{Fill, Fit, Stroke};
use mz_model::*;
use mz_render::{ImageProvider, RenderRequest, Renderer};
use mz_testkit::image::Rgba8Image;
use mz_time::{FrameRate, Lifespan};

const W: u32 = 192;
const H: u32 = 108;
const MEDIA: Id = Id::from_u128(9);

struct Card;

impl ImageProvider for Card {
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
}

/// The layer the effect goes on.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Subject {
    Photo,
    Text,
    Stroke,
    Drawing,
    Child,
}

fn subject(def: &mz_effects::EffectDef) -> Subject {
    let Some(am) = &def.am else {
        return Subject::Photo;
    };
    if !am.shaders.is_empty() {
        return Subject::Photo;
    }
    let aff = am.affinity.as_str();
    if def.tags.iter().any(|t| t == "parenting") {
        Subject::Child
    } else if am.kind == "text" || aff.starts_with("text") {
        Subject::Text
    } else if am.kind == "drawing" || aff.starts_with("freehand") {
        Subject::Drawing
    } else if aff.starts_with("stroke") || def.category == "drawing" || def.name.contains("Path") {
        Subject::Stroke
    } else {
        Subject::Photo
    }
}

fn content(subject: Subject) -> Content {
    match subject {
        Subject::Photo | Subject::Child => Content::Media(MediaContent {
            media: MEDIA,
            size: Vec2::new(1000.0, 667.0),
            fit: Fit::Fill,
            timing: ClipTiming::default(),
            volume: Track::fixed(1.0),
            muted: true,
        }),
        Subject::Text => Content::Text(TextContent {
            text: "Gold Motion\nnative".into(),
            style: TextStyle {
                size: Track::fixed(220.0),
                ..Default::default()
            },
            fill: Fill::solid(Color::rgba(0.9, 0.95, 1.0, 1.0)),
            animators: Vec::new(),
        }),
        Subject::Stroke => Content::Shape(ShapeContent {
            geometry: Geometry::Rect {
                size: Track::fixed(Vec2::new(900.0, 560.0)),
                radius: Track::fixed(80.0),
            },
            fill: Fill::None,
        }),
        Subject::Drawing => Content::Drawing(DrawingContent {
            strokes: (0..3)
                .map(|k| BrushStroke {
                    tool: BrushTool::Pen,
                    color: Color::rgba(0.95, 0.9, 0.3, 1.0),
                    width: 60.0,
                    points: (0..40)
                        .map(|i| {
                            let t = i as f32 / 39.0;
                            BrushPoint {
                                x: -450.0 + 900.0 * t,
                                y: -200.0 + 200.0 * k as f32 + 80.0 * (t * 9.0).sin(),
                                pressure: 1.0,
                            }
                        })
                        .collect(),
                })
                .collect(),
        }),
    }
}

fn scene(effect: Option<EffectInstance>, subject: Subject) -> Document {
    let mut doc = Document::new("sweep", 1920, 1080, FrameRate::FPS_30, 2000, 0, "test");
    doc.root.background = Color::rgba(0.1, 0.1, 0.12, 1.0);
    let mut photo = Element::new("photo", Lifespan::new(0, 2000), content(subject));
    if subject == Subject::Stroke {
        photo.decorations.stroke = Some(Stroke::solid(Color::rgba(0.3, 1.0, 0.6, 1.0), 40.0));
    }
    photo.transform.position = Track::keyed(vec![
        Keyframe::new(0.0, Vec3::new(200.0, 540.0, 0.0)),
        Keyframe::new(1.0, Vec3::new(1720.0, 540.0, 0.0)),
    ]);
    photo.transform.rotation =
        Track::keyed(vec![Keyframe::new(0.0, 0.0), Keyframe::new(1.0, 60.0)]);
    photo.effects = effect.into_iter().collect();
    let mut dot = Element::new(
        "dot",
        Lifespan::new(0, 2000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Ellipse {
                size: Track::fixed(Vec2::new(300.0, 300.0)),
            },
            fill: Fill::solid(Color::rgba(1.0, 0.85, 0.2, 1.0)),
        }),
    );
    dot.transform.position = Track::fixed(Vec3::new(1500.0, 300.0, 0.0));
    doc.root.elements = vec![Arc::new(dot), Arc::new(photo)];
    if subject == Subject::Child {
        // The same motion, relative to a parent turned and scaled at the frame's centre.
        let mut parent = Element::new("parent", Lifespan::new(0, 2000), Content::Null);
        parent.transform.position = Track::fixed(Vec3::new(960.0, 540.0, 0.0));
        parent.transform.rotation = Track::fixed(30.0);
        parent.transform.scale = Track::fixed(Vec2::new(0.7, 0.7));
        let mut child = (*doc.root.elements[1]).clone();
        child.parent = Some(parent.id);
        child.transform.position = Track::keyed(vec![
            Keyframe::new(0.0, Vec3::new(-760.0, 0.0, 0.0)),
            Keyframe::new(1.0, Vec3::new(760.0, 0.0, 0.0)),
        ]);
        doc.root.elements = vec![
            Arc::new(parent),
            doc.root.elements[0].clone(),
            Arc::new(child),
        ];
    }
    doc
}

fn render(r: &mut Renderer, doc: &Document) -> Result<Vec<u8>, String> {
    render_at(r, doc, (W, H))
}

fn render_at(r: &mut Renderer, doc: &Document, output: (u32, u32)) -> Result<Vec<u8>, String> {
    // Effect scripts run before the frame renders, as in the player and export.
    thread_local! {
        static SCRIPTS: std::cell::RefCell<mz_script::resolve::FrameResolver> =
            std::cell::RefCell::new(mz_script::resolve::FrameResolver::new(Default::default()).unwrap());
    }
    let out = SCRIPTS.with(|s| s.borrow_mut().resolve(doc, 1000.0));
    if std::env::var("MZ_SWEEP_ONLY").is_ok() {
        for (_, e) in &out.errors {
            eprintln!("script: {e}");
        }
        if let Some(d) = &out.document {
            for e in &d.root.elements {
                for fx in &e.effects {
                    eprintln!("{} groups {:?}", fx.effect, mz_effects::am::groups(fx));
                }
            }
        }
    }
    let resolved = out.document;
    let doc = resolved.as_ref().unwrap_or(doc);
    let req = RenderRequest {
        document: doc,
        scene: &doc.root,
        time: 1000.0,
        output,
    };
    let px = r
        .render_to_rgba8(&req, &mut Card)
        .map_err(|e| e.to_string())?;
    r.gpu.check_error("sweep").map_err(|e| e.to_string())?;
    Ok(px)
}

/// One line per problem: `<id> <kind>`.
fn problem(base: &[u8], px: &[u8]) -> Option<&'static str> {
    if px.len() != base.len() {
        return Some("size");
    }
    // A real change, not the anti-aliasing difference of drawing through a layer: at least
    // 0.2 % of pixels differ clearly.
    let changed = px
        .chunks_exact(4)
        .zip(base.chunks_exact(4))
        .filter(|(a, b)| a.iter().zip(*b).any(|(x, y)| x.abs_diff(*y) > 12))
        .count();
    if changed * 500 < px.len() / 4 {
        return Some("no-change");
    }
    None
}

/// Whether moving any one setting to an end of its range (or flipping a switch) changes the
/// frame.
fn responds(r: &mut Renderer, def: &mz_effects::EffectDef, base: &[u8], subject: Subject) -> bool {
    use mz_effects::ParamKind;
    use mz_model::effect::Param;
    for p in &def.params {
        let tries: Vec<Param> = match &p.kind {
            // The ends, and a point inside (a full number of turns lands back where it began).
            ParamKind::Float { min, max, .. } => [0.0, 1.0, 0.13]
                .iter()
                .map(|t| Param::Float(Track::fixed(min + (max - min) * t)))
                .collect(),
            ParamKind::Offset { .. } | ParamKind::Point { .. } => {
                vec![Param::Vec2(Track::fixed(Vec2::new(120.0, -80.0)))]
            }
            ParamKind::Vec3 { .. } => vec![Param::Vec3(Track::fixed(Vec3::new(30.0, 40.0, 20.0)))],
            ParamKind::Bool { default } => vec![Param::Bool(!default)],
            ParamKind::Choice { options, .. } => {
                options.iter().map(|o| Param::Choice(o.clone())).collect()
            }
            ParamKind::Color { .. } => {
                vec![Param::Color(Track::fixed(Color::rgba(1.0, 0.0, 0.5, 1.0)))]
            }
            _ => Vec::new(),
        };
        for v in tries {
            let mut inst = default_instance(def);
            inst.params.insert(p.name.clone(), v);
            if let Ok(px) = render(r, &scene(Some(inst), subject)) {
                if problem(base, &px).is_none() {
                    return true;
                }
            }
        }
    }
    false
}

fn known_path() -> std::path::PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../effects/gm/known-issues.txt")
}

#[test]
fn every_gold_effect_renders() {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let only = std::env::var("MZ_SWEEP_ONLY").ok();
    let png = std::env::var("MZ_SWEEP_PNG").ok();
    if let Some(dir) = &png {
        std::fs::create_dir_all(dir).unwrap();
    }
    let mut bases: BTreeMap<String, Vec<u8>> = BTreeMap::new();
    let mut found: BTreeMap<String, String> = BTreeMap::new();
    let started = std::time::Instant::now();
    let mut count = 0;
    for def in registry().effects.iter().filter(|d| d.am.is_some()) {
        if only.as_ref().is_some_and(|o| !def.id.contains(o.as_str())) {
            continue;
        }
        count += 1;
        let sub = subject(def);
        let key = format!("{sub:?}");
        if !bases.contains_key(&key) {
            bases.insert(key.clone(), render(&mut r, &scene(None, sub)).unwrap());
        }
        let base = bases[&key].clone();
        let result = render(&mut r, &scene(Some(default_instance(def)), sub));
        if let (Some(dir), Ok(px)) = (&png, &result) {
            let img = Rgba8Image {
                width: W,
                height: H,
                pixels: px.clone(),
            };
            img.write_png(&Path::new(dir).join(format!("{}.png", def.id)))
                .unwrap();
        }
        let kind = match result {
            Err(e) if e.contains("shader") || e.contains("link") => {
                if only.is_some() {
                    eprintln!("{}: {e}", def.id);
                }
                "compile".to_owned()
            }
            Err(e) => format!(
                "error {}",
                e.lines()
                    .next()
                    .unwrap_or("")
                    .chars()
                    .take(60)
                    .collect::<String>()
            ),
            Ok(px) => match problem(&base, &px) {
                // Neutral at its defaults (colour tools, transitions at 0 %): fine if any
                // setting moved to an end of its range changes the frame.
                Some("no-change") if responds(&mut r, def, &base, sub) => continue,
                Some(k) => k.to_owned(),
                None => continue,
            },
        };
        found.insert(def.id.clone(), kind);
    }
    eprintln!(
        "swept {count} Gold effects in {:.1} s: {} with issues",
        started.elapsed().as_secs_f32(),
        found.len()
    );
    let lines: Vec<String> = found.iter().map(|(id, k)| format!("{id} {k}")).collect();
    if std::env::var("MZ_SWEEP_WRITE").is_ok() {
        let mut text = String::from(
            "# Gold effects with known issues (tests/am_sweep.rs); regenerate with MZ_SWEEP_WRITE=1.\n",
        );
        for l in &lines {
            text.push_str(l);
            text.push('\n');
        }
        std::fs::write(known_path(), text).unwrap();
        return;
    }
    if only.is_some() {
        for l in &lines {
            eprintln!("{l}");
        }
        return;
    }
    let known: BTreeMap<String, String> = std::fs::read_to_string(known_path())
        .unwrap_or_default()
        .lines()
        .filter(|l| !l.starts_with('#') && !l.trim().is_empty())
        .filter_map(|l| l.split_once(' '))
        .map(|(a, b)| (a.to_owned(), b.to_owned()))
        .collect();
    let new: Vec<&String> = lines
        .iter()
        .filter(|l| {
            let (id, k) = l.split_once(' ').unwrap();
            known.get(id).map(String::as_str) != Some(k)
        })
        .collect();
    let fixed: Vec<&String> = known.keys().filter(|id| !found.contains_key(*id)).collect();
    assert!(
        new.is_empty() && fixed.is_empty(),
        "new issues:\n{}\nfixed (remove from known-issues.txt):\n{}",
        new.iter()
            .map(|s| s.as_str())
            .collect::<Vec<_>>()
            .join("\n"),
        fixed
            .iter()
            .map(|s| s.as_str())
            .collect::<Vec<_>>()
            .join("\n")
    );
}

#[test]
#[ignore = "slow: measures every effect; run by hand to refresh cost.json"]
fn effect_cost() {
    const SIZE: (u32, u32) = (540, 960);
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    // The fastest of a few frames, after one that compiles the shaders.
    let time = |r: &mut Renderer, doc: &Document| -> Option<f64> {
        render_at(r, doc, SIZE).ok()?;
        (0..3)
            .map(|_| {
                let t = std::time::Instant::now();
                render_at(r, doc, SIZE).map(|_| t.elapsed().as_secs_f64() * 1000.0)
            })
            .collect::<Result<Vec<_>, _>>()
            .ok()?
            .into_iter()
            .reduce(f64::min)
    };
    let mut bases: BTreeMap<String, f64> = BTreeMap::new();
    let mut cost = BTreeMap::new();
    for def in registry()
        .effects
        .iter()
        .filter(|d| d.am.is_some() && !d.hidden)
    {
        let sub = subject(def);
        let key = format!("{sub:?}");
        if !bases.contains_key(&key) {
            let t = time(&mut r, &scene(None, sub)).unwrap();
            bases.insert(key.clone(), t);
        }
        if let Some(t) = time(&mut r, &scene(Some(default_instance(def)), sub)) {
            let ms = ((t - bases[&key]).max(0.0) * 100.0).round() / 100.0;
            cost.insert(def.id.clone(), ms);
        }
    }
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../effects/gm/cost.json");
    let mut text = String::from("{\n");
    let n = cost.len();
    for (i, (id, ms)) in cost.iter().enumerate() {
        text.push_str(&format!(
            " \"{id}\": {ms}{}\n",
            if i + 1 < n { "," } else { "" }
        ));
    }
    text.push_str("}\n");
    std::fs::write(&path, text).unwrap();
    eprintln!("timed {n} effects into {}", path.display());
}

/// Every Gold shader passes glslangValidator, which holds GLSL ES 1.00 as strictly as Mali
/// drivers do (no `int` overloads of `min`/`max`, no implicit int→float).
#[test]
fn gold_shaders_pass_glslang() {
    if std::process::Command::new("glslangValidator")
        .arg("--version")
        .output()
        .is_err()
    {
        eprintln!("glslangValidator not installed; skipping (scripts/setup-build-toolchain.sh)");
        return;
    }
    let dir = std::env::temp_dir().join(format!("mz-am-glsl-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let mut failures = Vec::new();
    for def in registry().effects.iter() {
        let Some(am) = &def.am else { continue };
        for (i, sh) in am.shaders.iter().enumerate() {
            let srcs = [
                ("frag", mz_effects::am::fragment_source(def, am, sh)),
                ("vert", mz_effects::am::vertex_source(def, am, sh)),
            ];
            for (stage, src) in srcs {
                let f = dir.join(format!("{}-{i}.{stage}", def.id));
                std::fs::write(&f, &src).unwrap();
                let o = std::process::Command::new("glslangValidator")
                    .arg(&f)
                    .output()
                    .unwrap();
                if !o.status.success() {
                    let log = String::from_utf8_lossy(&o.stdout);
                    let first = log.lines().find(|l| l.starts_with("ERROR")).unwrap_or("");
                    failures.push(format!("{} {stage}{i}: {first}", def.id));
                }
            }
        }
    }
    std::fs::remove_dir_all(dir).unwrap();
    assert!(
        failures.is_empty(),
        "{} shaders fail:\n{}",
        failures.len(),
        failures.join("\n")
    );
}
