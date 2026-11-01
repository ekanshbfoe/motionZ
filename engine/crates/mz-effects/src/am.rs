//! Gold Motion / Alight Motion effect XMLs (ADR-0024), loaded as they are: parameters, the pass
//! graph, shader groups and scripts. Shader bodies are GLSL ES 1.00 written against the AM header,
//! which [`fragment_source`] and [`vertex_source`] supply.

use std::sync::Arc;

use crate::{Display, EffectDef, Margin, ParamDef, ParamKind, ParamUi, Unit};

/// The instance parameter carrying the shader groups a script picked this frame, as `"0,2"`.
pub const GROUPS: &str = "__groups";

/// The shader groups to run for `inst`: what its script picked, else group 0.
pub fn groups(inst: &mz_model::EffectInstance) -> Vec<i32> {
    match inst.params.get(GROUPS) {
        Some(mz_model::effect::Param::Text(s)) => {
            s.split(',').filter_map(|x| x.trim().parse().ok()).collect()
        }
        _ => vec![0],
    }
}

/// A bundled image Gold effects sample, decoded to straight RGBA8 (top row first).
pub fn image(path: &str) -> Option<(u32, u32, Vec<u8>)> {
    let bytes = crate::sources::IMAGES.iter().find(|(p, _)| *p == path)?.1;
    let mut dec = png::Decoder::new(std::io::Cursor::new(bytes));
    dec.set_transformations(png::Transformations::EXPAND | png::Transformations::STRIP_16);
    let mut reader = dec.read_info().ok()?;
    let mut buf = vec![0; reader.output_buffer_size()?];
    let info = reader.next_frame(&mut buf).ok()?;
    let px = &buf[..info.buffer_size()];
    let n = (info.width * info.height) as usize;
    let rgba = match info.color_type {
        png::ColorType::Rgba => px.to_vec(),
        png::ColorType::Rgb => px
            .chunks_exact(3)
            .flat_map(|c| [c[0], c[1], c[2], 255])
            .collect(),
        png::ColorType::GrayscaleAlpha => px
            .chunks_exact(2)
            .flat_map(|c| [c[0], c[0], c[0], c[1]])
            .collect(),
        png::ColorType::Grayscale => px.iter().flat_map(|g| [*g, *g, *g, 255]).collect(),
        png::ColorType::Indexed => return None,
    };
    (rgba.len() == n * 4).then_some((info.width, info.height, rgba))
}

/// What an AM effect needs beyond its parameters.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct AmEffect {
    pub textures: Vec<AmTexture>,
    /// Empty: one pass straight to the output.
    pub passes: Vec<AmPass>,
    /// By group; a script picks which groups run (group 0 without one).
    pub shaders: Vec<AmShader>,
    /// `animate(env, el, p)` run every frame.
    pub script: Option<String>,
    /// A built-in script (`com.alightcreative.script.*`).
    pub external_script: Option<String>,
    /// The parameter giving how many times the pass chain repeats.
    pub iterations: Option<String>,
    /// `compat="acScreenNorm-y"`: screen coordinates run top-down for this shader.
    pub flip_y: bool,
    /// `shader` (the default), `text`, `drawing` or `video`.
    pub kind: String,
    /// What the effect is meant for (`text!`, `stroke!`, `freehand!`, ...), as Gold declares it.
    pub affinity: String,
    /// Fixed values for parameters without UI (`<float id value>`, `<param>`).
    pub constants: Vec<(String, f32)>,
}

#[derive(Clone, Debug, PartialEq)]
pub struct AmTexture {
    pub id: String,
    pub src: TexSrc,
    /// A buffer's size is the screen's divided by this.
    pub downsample: f32,
}

#[derive(Clone, Debug, PartialEq)]
pub enum TexSrc {
    /// The layer as it arrives at this effect.
    Content,
    /// A pass target.
    Buffer,
    /// The composition under the layer.
    Comp,
    /// A bundled image, by path relative to the effects folder.
    Image(String),
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct AmPass {
    /// The buffer this pass renders into; None renders the effect's output.
    pub target: Option<String>,
    /// Runs another effect (by id) instead of this effect's shader.
    pub effect: Option<String>,
    /// Values for the other effect's parameters.
    pub values: Vec<(String, f32)>,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct AmShader {
    pub group: i32,
    pub fragment: String,
    pub vertex: Option<String>,
    /// `precision="medium"`.
    pub medium: bool,
}

impl AmEffect {
    /// The shader of `group`, falling back to the first one.
    pub fn shader(&self, group: i32) -> Option<&AmShader> {
        self.shaders
            .iter()
            .find(|s| s.group == group)
            .or_else(|| self.shaders.first())
    }
}

fn floats(s: &str) -> Vec<f32> {
    s.split(',')
        .filter_map(|v| v.trim().parse::<f32>().ok())
        .collect()
}

fn float(s: Option<&str>, or: f32) -> f32 {
    s.and_then(|v| v.trim().parse::<f32>().ok()).unwrap_or(or)
}

fn pair(s: Option<&str>) -> Option<[f32; 2]> {
    let v = floats(s?);
    (v.len() >= 2).then(|| [v[0], v[1]])
}

/// `#AARRGGBB` or `#RRGGBB` as straight RGBA.
fn color(s: Option<&str>) -> [f32; 4] {
    let hex = s.unwrap_or("#FFFFFFFF").trim().trim_start_matches('#');
    let Ok(n) = u32::from_str_radix(hex, 16) else {
        return [1.0; 4];
    };
    let n = if hex.len() <= 6 { 0xFF00_0000 | n } else { n };
    let c = |shift: u32| ((n >> shift) & 0xFF) as f32 / 255.0;
    [c(16), c(8), c(0), c(24)]
}

fn display(t: Option<&str>) -> Display {
    match t.unwrap_or("") {
        "integer" => Display::Integer,
        "percent" => Display::Percent,
        "relative-percent" => Display::RelativePercent,
        "angle" => Display::Angle,
        "angle-range" => Display::AngleRange,
        "seconds" => Display::Seconds,
        "frames" => Display::Frames,
        "hz" => Display::Hz,
        "rpm" => Display::Rpm,
        "kelvin" => Display::Kelvin,
        _ => Display::Number,
    }
}

fn targets(s: Option<&str>) -> Vec<String> {
    s.map(|t| {
        t.split(',')
            .map(|x| x.trim().to_owned())
            .filter(|x| !x.is_empty())
            .collect()
    })
    .unwrap_or_default()
}

fn ident_ok(s: &str) -> bool {
    !s.is_empty() && s.chars().all(|c| c.is_ascii_alphanumeric() || c == '_')
}

/// Parses one effect XML. `path` is where it came from (kept as the effect's origin).
pub fn parse(xml: &str, path: &str) -> Result<EffectDef, String> {
    let doc = roxmltree::Document::parse(xml).map_err(|e| format!("{path}: {e}"))?;
    let root = doc.root_element();
    if root.tag_name().name() != "effect" {
        return Err(format!("{path}: not an effect"));
    }
    let a = |n: &str| root.attribute(n);
    let id = a("id").ok_or_else(|| format!("{path}: no id"))?.to_owned();
    let flag = |n: &str| a(n) == Some("true");
    let mut am = AmEffect {
        flip_y: a("compat").is_some_and(|c| c.contains("acScreenNorm-y")),
        kind: a("type").unwrap_or("shader").to_owned(),
        affinity: a("affinity").unwrap_or("").to_owned(),
        ..Default::default()
    };
    let mut params = Vec::new();
    let mut labels = 0;
    for node in root.children().filter(|n| n.is_element()) {
        match node.tag_name().name() {
            "params" => {
                for p in node.children().filter(|n| n.is_element()) {
                    if let Some(def) = param(p, &mut am, &mut labels) {
                        params.push(def);
                    }
                }
            }
            "passes" => {
                for p in node.children().filter(|n| n.has_tag_name("pass")) {
                    am.passes.push(AmPass {
                        target: p.attribute("target").map(str::to_owned),
                        effect: p.attribute("effect").map(str::to_owned),
                        values: p
                            .children()
                            .filter(|n| n.has_tag_name("float"))
                            .filter_map(|f| {
                                Some((
                                    f.attribute("id")?.to_owned(),
                                    float(f.attribute("value"), 0.0),
                                ))
                            })
                            .collect(),
                    });
                }
            }
            "shader" => {
                let src = node.text().unwrap_or("").to_owned();
                let group = node
                    .attribute("group")
                    .and_then(|g| g.trim().parse().ok())
                    .unwrap_or(0);
                let medium = node.attribute("precision") == Some("medium");
                let vertex = node.attribute("type") == Some("vertex");
                match am.shaders.iter_mut().find(|s| s.group == group) {
                    Some(s) if vertex => s.vertex = Some(src),
                    Some(s) => {
                        s.fragment = src;
                        s.medium = medium;
                    }
                    None => am.shaders.push(AmShader {
                        group,
                        fragment: if vertex { String::new() } else { src.clone() },
                        vertex: vertex.then_some(src),
                        medium,
                    }),
                }
            }
            "script" => {
                if let Some(ext) = node.attribute("external") {
                    am.external_script = Some(ext.to_owned());
                } else {
                    am.script = node.text().map(str::to_owned);
                }
            }
            "iterations" => am.iterations = node.attribute("param").map(str::to_owned),
            _ => {}
        }
    }
    am.shaders.retain(|s| !s.fragment.trim().is_empty());
    // Script-only effects (blink, jitter, echo) change the layer rather than its pixels; with
    // neither a shader nor a script there is nothing to offer.
    let empty = am.shaders.is_empty() && am.script.is_none() && am.external_script.is_none();
    Ok(EffectDef {
        id,
        name: a("name").unwrap_or("").to_owned(),
        category: a("category").unwrap_or("other").to_owned(),
        description: a("desc").or(a("description")).unwrap_or("").to_owned(),
        tags: targets(a("tags")),
        origin: path.to_owned(),
        hidden: flag("internal") || flag("deprecated") || flag("hidden") || empty,
        params,
        margin: Margin::default(),
        passes: Vec::new(),
        common: String::new(),
        am: Some(Arc::new(am)),
    })
}

fn param(p: roxmltree::Node<'_, '_>, am: &mut AmEffect, labels: &mut usize) -> Option<ParamDef> {
    let at = |n: &str| p.attribute(n);
    let tag = p.tag_name().name();
    let mut name = at("id").unwrap_or("").to_owned();
    let label = at("label").or(at("text")).unwrap_or("").to_owned();
    let mut ui = ParamUi {
        step: at("step").and_then(|s| s.trim().parse().ok()),
        display: display(at("type")),
        ticks: at("ticks").map(floats).unwrap_or_default(),
        snap: at("snap").map(floats).unwrap_or_default(),
        logscale: at("logscale") == Some("true"),
        hidden: at("enabled") == Some("false"),
        targets: targets(at("enableTargets").or(at("enablestarget"))),
    };
    let kind = match tag {
        "slider" | "spinner" => {
            let default = float(at("default"), 0.0);
            let (mut min, mut max) = (float(at("min"), default), float(at("max"), default));
            if min > max {
                std::mem::swap(&mut min, &mut max);
            }
            ParamKind::Float {
                default,
                min: min.min(default),
                max: max.max(default),
                unit: Unit::None,
            }
        }
        "switch" | "checkbox" => ParamKind::Bool {
            default: at("default") == Some("true"),
        },
        "color" => ParamKind::Color {
            default: color(at("default")),
            alpha: at("alpha") != Some("false"),
        },
        "point" => ParamKind::Offset {
            default: pair(at("default")).unwrap_or([0.0, 0.0]),
            min: pair(at("min")),
            max: pair(at("max")),
        },
        "selector" => {
            let mut options = Vec::new();
            let mut values = Vec::new();
            let mut option_targets = Vec::new();
            for (i, c) in p
                .children()
                .filter(|n| n.has_tag_name("choice"))
                .enumerate()
            {
                let v = c
                    .attribute("value")
                    .and_then(|v| v.trim().parse().ok())
                    .unwrap_or(i as i32);
                let mut l = c.attribute("label").unwrap_or("").to_owned();
                if l.is_empty() || options.contains(&l) {
                    l = format!("{l} {v}").trim().to_owned();
                }
                options.push(l);
                values.push(v);
                option_targets.push(targets(c.attribute("enableTargets")));
            }
            if options.is_empty() {
                return None;
            }
            let want = at("default")
                .and_then(|d| d.trim().parse::<i32>().ok())
                .unwrap_or(values[0]);
            let default = values.iter().position(|v| *v == want).unwrap_or(0);
            if option_targets.iter().all(Vec::is_empty) {
                option_targets.clear();
            }
            ParamKind::Choice {
                options,
                default,
                values,
                targets: option_targets,
            }
        }
        "xyz" => {
            let d = at("default").map(floats).unwrap_or_default();
            let fill = if at("type") == Some("scale") {
                1.0
            } else {
                0.0
            };
            let get = |i: usize| d.get(i).copied().unwrap_or(fill);
            ui.display = Display::Number;
            ParamKind::Vec3 {
                default: [get(0), get(1), get(2)],
            }
        }
        "orient" => ParamKind::Orient {
            invert: at("invert") == Some("true"),
        },
        "hue-disc" => ParamKind::Hue {
            bias: at("bias") == Some("true"),
        },
        "section" | "tip" => {
            *labels += 1;
            name = format!("_label{labels}");
            ParamKind::Label { tip: tag == "tip" }
        }
        "texture" => {
            let src = match at("srcType").unwrap_or("content") {
                "buffer" => TexSrc::Buffer,
                "comp" => TexSrc::Comp,
                "image" => TexSrc::Image(at("src").unwrap_or("").to_owned()),
                _ => TexSrc::Content,
            };
            am.textures.push(AmTexture {
                id: name,
                src,
                downsample: float(at("downsample"), 1.0).max(1.0),
            });
            return None;
        }
        "float" => {
            am.constants.push((name, float(at("value"), 0.0)));
            return None;
        }
        "param" => {
            match at("type") {
                Some("texture") => am.textures.push(AmTexture {
                    id: name,
                    src: TexSrc::Content,
                    downsample: 1.0,
                }),
                Some("bool") => {
                    return Some(ParamDef {
                        name,
                        label,
                        kind: ParamKind::Bool { default: false },
                        ui: ParamUi {
                            hidden: true,
                            ..Default::default()
                        },
                    })
                }
                _ => am.constants.push((name, 0.0)),
            }
            return None;
        }
        _ => return None,
    };
    if !ident_ok(&name) {
        return None;
    }
    Some(ParamDef {
        name,
        label,
        kind,
        ui,
    })
}

/// The AM header both stages share: built-in uniforms, varyings and the image struct. Original
/// code reproducing the names and meanings Gold's shaders expect (ADR-0024).
const COMMON: &str = r#"uniform highp vec2 acProjectSize;
uniform highp vec2 acScreenSize;
uniform highp vec2 acPreviewSize;
uniform highp vec2 acLayerScale;
uniform highp vec2 acLayerCenter;
uniform highp vec2 acLayerCenterNorm;
uniform highp vec2 acLayerPivot;
uniform highp vec2 acLayerSize;
uniform highp vec2 acLayerSizeNorm;
uniform highp vec2 acVelocity;
uniform highp float acAngularVelocity;
uniform highp float acScaleVelocity;
uniform highp float acTime;
uniform highp float acStartTime;
uniform highp float acEndTime;
uniform highp int acPass;
uniform highp int acIter;
uniform highp mat3 acLayerTransform;
uniform highp mat4 acScreenToLayer;
uniform highp mat4 acLayerToScreen;
uniform highp mat4 acVtoRSpace;
uniform bool acShowGuides;
varying vec2 acScreenNorm;
varying vec2 acLayerNorm;
struct AC_ImageInfo {
    sampler2D texture;
    highp vec2 size;
};
"#;

fn precision(medium: bool) -> &'static str {
    if medium {
        "precision mediump float;\nprecision mediump int;\n"
    } else {
        "#ifdef GL_FRAGMENT_PRECISION_HIGH\nprecision highp float;\nprecision highp int;\n#else\nprecision mediump float;\nprecision mediump int;\n#endif\n"
    }
}

fn uniforms(def: &EffectDef, am: &AmEffect, s: &mut String) {
    for p in &def.params {
        let ty = match p.kind {
            ParamKind::Float { .. } => "float",
            ParamKind::Int { .. } | ParamKind::Choice { .. } => "int",
            ParamKind::Bool { .. } => "bool",
            ParamKind::Color { .. } => "vec4",
            ParamKind::Point { .. } | ParamKind::Offset { .. } => "vec2",
            ParamKind::Vec3 { .. } | ParamKind::Hue { .. } => "vec3",
            ParamKind::Orient { .. } => "mat4",
            ParamKind::Layer | ParamKind::Lut | ParamKind::Label { .. } => continue,
        };
        // Both stages declare every uniform; precisions must match for the program to link.
        let q = if ty == "bool" { "" } else { "highp " };
        s.push_str(&format!("uniform {q}{ty} {};\n", p.name));
    }
    for (name, _) in &am.constants {
        if def.param(name).is_none() {
            s.push_str(&format!("uniform highp float {name};\n"));
        }
    }
    for t in &am.textures {
        s.push_str(&format!("uniform AC_ImageInfo {};\n", t.id));
    }
}

/// Words GLSL ES 1.00 reserves that effects use as names; they become `mz_<word>`.
const RESERVED: [&str; 4] = ["active", "input", "output", "filter"];

fn ident_char(c: char) -> bool {
    c.is_ascii_alphanumeric() || c == '_'
}

/// Replaces the whole word `word` in `s` with `with`.
fn replace_word(s: &str, word: &str, with: &str) -> String {
    let mut out = String::with_capacity(s.len());
    let mut last = 0;
    for (i, _) in s.match_indices(word) {
        let end = i + word.len();
        let whole = !s[..i].ends_with(ident_char) && !s[end..].starts_with(ident_char);
        if whole && i >= last {
            out.push_str(&s[last..i]);
            out.push_str(with);
            last = end;
        }
    }
    out.push_str(&s[last..]);
    out
}

/// A variable declared in a shader body: its name, whether it is an `int`, and the byte
/// range of `body` it is visible in.
struct Decl {
    name: String,
    int: bool,
    scope: std::ops::Range<usize>,
}

const TYPES: [&str; 13] = [
    "int",
    "float",
    "vec2",
    "vec3",
    "vec4",
    "bool",
    "mat2",
    "mat3",
    "mat4",
    "ivec2",
    "ivec3",
    "ivec4",
    "sampler2D",
];

/// Identifiers in `s` with their byte offsets.
fn words(s: &str) -> Vec<(usize, &str)> {
    let mut out = Vec::new();
    let mut start = None;
    for (i, c) in s.char_indices().chain(std::iter::once((s.len(), ' '))) {
        match (ident_char(c), start) {
            (true, None) => start = Some(i),
            (false, Some(st)) => {
                out.push((st, &s[st..i]));
                start = None;
            }
            _ => {}
        }
    }
    out
}

/// Index just past the `close` matching the `open` bracket at `at`.
fn matching(s: &str, at: usize, open: char, close: char) -> Option<usize> {
    let mut depth = 0;
    for (i, c) in s[at..].char_indices() {
        if c == open {
            depth += 1;
        } else if c == close {
            depth -= 1;
            if depth == 0 {
                return Some(at + i + 1);
            }
        }
    }
    None
}

/// The innermost `open` bracket before `pos` that is still open there.
fn enclosing(s: &str, pos: usize, open: char, close: char) -> Option<usize> {
    let mut depth = 0;
    for (i, c) in s[..pos].char_indices().rev() {
        if c == close {
            depth += 1;
        } else if c == open {
            if depth == 0 {
                return Some(i);
            }
            depth -= 1;
        }
    }
    None
}

/// Where a declaration at `at` stops being visible: the end of its block, or for a loop
/// counter or a parameter, the end of the loop body or function body that follows the `(…)`.
fn scope_end(body: &str, at: usize) -> usize {
    if let Some(paren) = enclosing(body, at, '(', ')') {
        if let Some(close) = matching(body, paren, '(', ')') {
            let next = close + body[close..].len() - body[close..].trim_start().len();
            return if body[next..].starts_with('{') {
                matching(body, next, '{', '}').unwrap_or(body.len())
            } else {
                body[next..].find(';').map_or(body.len(), |i| next + i + 1)
            };
        }
    }
    enclosing(body, at, '{', '}')
        .and_then(|b| matching(body, b, '{', '}'))
        .unwrap_or(body.len())
}

/// Every variable `body` declares, including the later names of `int a = 1, b;`.
fn declarations(body: &str) -> Vec<Decl> {
    let ws = words(body);
    let mut out = Vec::new();
    for (k, w) in ws.windows(2).enumerate() {
        let ((_, ty), (at, name)) = (w[0], w[1]);
        if !TYPES.contains(&ty) || name.starts_with(|c: char| c.is_ascii_digit()) {
            continue;
        }
        let after = body[at + name.len()..].trim_start();
        if after.starts_with('(') {
            continue; // a function
        }
        let int = ty == "int";
        let end = scope_end(body, at);
        out.push(Decl {
            name: name.to_string(),
            int,
            scope: at..end,
        });
        // `, b` at the same depth until the statement ends.
        let mut depth = 0;
        let mut i = at + name.len();
        while let Some(c) = body[i..].chars().next() {
            match c {
                '(' => depth += 1,
                ')' if depth == 0 => break,
                ')' => depth -= 1,
                ';' | '{' => break,
                ',' if depth == 0 => {
                    if let Some(&(nat, n)) = ws[k + 2..].iter().find(|(p, _)| *p > i) {
                        out.push(Decl {
                            name: n.to_string(),
                            int,
                            scope: nat..end,
                        });
                    }
                }
                _ => {}
            }
            i += c.len_utf8();
        }
    }
    out
}

/// Whether `name` is an `int` at `pos`: the latest declaration visible there says so.
fn int_at(decls: &[Decl], name: &str, pos: usize) -> bool {
    decls
        .iter()
        .filter(|d| d.name == name && d.scope.contains(&pos))
        .max_by_key(|d| d.scope.start)
        .is_some_and(|d| d.int)
}

/// Whether the expression `arg`, used at `pos`, is an `int`: no float literals, and every
/// name in it is an `int` there once `int(…)` casts and calls to the int built-ins are taken out.
fn is_int(arg: &str, decls: &[Decl], pos: usize) -> bool {
    let mut a = arg.to_string();
    let casts = ["int"].into_iter().chain(INT_FNS.iter().map(|f| f.2));
    for cast in casts {
        let call = format!("{cast}(");
        while let Some(i) = a.find(&call).filter(|&i| !a[..i].ends_with(ident_char)) {
            let Some(end) = matching(&a, i + cast.len(), '(', ')') else {
                return false;
            };
            a.replace_range(i..end, "0");
        }
    }
    if a.contains('.') || a.trim().is_empty() {
        return false;
    }
    words(&a)
        .iter()
        .all(|(_, w)| w.starts_with(|c: char| c.is_ascii_digit()) || int_at(decls, w, pos))
}

/// Built-ins GLSL ES 1.00 has only for floats, with their argument counts and the int
/// versions that replace them.
const INT_FNS: [(&str, usize, &str, &str); 4] = [
    (
        "min",
        2,
        "mzMinI",
        "int mzMinI(int a, int b) { return a < b ? a : b; }",
    ),
    (
        "max",
        2,
        "mzMaxI",
        "int mzMaxI(int a, int b) { return a > b ? a : b; }",
    ),
    (
        "abs",
        1,
        "mzAbsI",
        "int mzAbsI(int a) { return a < 0 ? -a : a; }",
    ),
    (
        "clamp",
        3,
        "mzClampI",
        "int mzClampI(int a, int lo, int hi) { return a < lo ? lo : (a > hi ? hi : a); }",
    ),
];

/// GLSL ES 1.00 has only float `min`, `max`, `abs` and `clamp`. AM effects call them with
/// ints, which Mesa and Adreno accept but Mali and glslang reject; those calls get int versions.
fn int_builtins(src: &str, decls: &[Decl], range: std::ops::Range<usize>) -> String {
    let body = &src[..range.end];
    let mut out = String::with_capacity(range.len());
    let mut i = range.start;
    while i < body.len() {
        let rest = &body[i..];
        let call = INT_FNS
            .iter()
            .find(|f| rest.starts_with(f.0) && rest[f.0.len()..].starts_with('('));
        let boundary = !body[..i].ends_with(|c: char| ident_char(c) || c == '.');
        if let (Some(&(name, n, int_name, _)), true) = (call, boundary) {
            let open = i + name.len();
            if let Some(end) = matching(body, open, '(', ')') {
                let inner = int_builtins(src, decls, open + 1..end - 1);
                let args = top_level_args(&inner);
                let int = args.len() == n && args.iter().all(|a| is_int(a, decls, i));
                out.push_str(if int { int_name } else { name });
                out.push('(');
                out.push_str(&inner);
                out.push(')');
                i = end;
                continue;
            }
        }
        let c = rest.chars().next().unwrap();
        out.push(c);
        i += c.len_utf8();
    }
    out
}

fn top_level_args(s: &str) -> Vec<&str> {
    let mut args = Vec::new();
    let (mut depth, mut start) = (0, 0);
    for (i, c) in s.char_indices() {
        match c {
            '(' => depth += 1,
            ')' => depth -= 1,
            ',' if depth == 0 => {
                args.push(&s[start..i]);
                start = i + 1;
            }
            _ => {}
        }
    }
    args.push(&s[start..]);
    args
}

/// Each `AC_ImageInfo name` function parameter at or after `from`, as (start, end, name).
fn image_params(body: &str) -> Vec<(usize, usize, String)> {
    const T: &str = "AC_ImageInfo";
    let mut out = Vec::new();
    for (at, _) in body.match_indices(T) {
        let rest = &body[at + T.len()..];
        let name: String = rest
            .trim_start()
            .chars()
            .take_while(|&c| ident_char(c))
            .collect();
        let inside = enclosing(body, at, '(', ')').is_some();
        if !inside || name.is_empty() || body[..at].ends_with(ident_char) {
            continue;
        }
        let end = at + T.len() + (rest.len() - rest.trim_start().len()) + name.len();
        out.push((at, end, name));
    }
    out
}

/// Adreno drivers lose function parameters next to an `AC_ImageInfo` parameter (a struct
/// holding a sampler): `img` and the other parameters come out undeclared. Such parameters
/// become a `sampler2D` and a `vec2`, and calls pass a uniform's or parameter's fields.
fn flatten_images(body: &str) -> String {
    // Functions taking images, and which argument positions are images.
    let mut takes: Vec<(String, usize)> = Vec::new();
    for (at, _, _) in image_params(body) {
        let open = enclosing(body, at, '(', ')').unwrap();
        let fname = words(&body[..open]).last().map(|w| w.1.to_string());
        let index = top_level_args(&body[open + 1..at]).len() - 1;
        if let Some(f) = fname {
            takes.push((f, index));
        }
    }
    if takes.is_empty() {
        return body.to_string();
    }
    // Calls: an image argument (a plain name) becomes its two fields.
    let mut out = String::with_capacity(body.len() + 64);
    let mut i = 0;
    while i < body.len() {
        let boundary = !body[..i].ends_with(ident_char);
        let call = takes.iter().find(|(f, _)| {
            boundary && body[i..].starts_with(f.as_str()) && body[i + f.len()..].starts_with('(')
        });
        if let Some((f, _)) = call {
            let open = i + f.len();
            if let Some(end) = matching(body, open, '(', ')') {
                let inner = flatten_images(&body[open + 1..end - 1]);
                let args: Vec<String> = top_level_args(&inner)
                    .iter()
                    .enumerate()
                    .map(|(k, a)| {
                        let t = a.trim();
                        let image = takes.iter().any(|(g, n)| g == f && *n == k);
                        if image && !t.is_empty() && t.chars().all(ident_char) {
                            format!("{t}.texture, {t}.size")
                        } else {
                            a.to_string()
                        }
                    })
                    .collect();
                out.push_str(f);
                out.push('(');
                out.push_str(&args.join(","));
                out.push(')');
                i = end;
                continue;
            }
        }
        let c = body[i..].chars().next().unwrap();
        out.push(c);
        i += c.len_utf8();
    }
    // Parameters, last first so earlier offsets hold: the declaration and its fields' uses.
    for (at, end, name) in image_params(&out).into_iter().rev() {
        let scope = scope_end(&out, at);
        let used = out[end..scope]
            .replace(&format!("{name}.texture"), &format!("{name}_texture"))
            .replace(&format!("{name}.size"), &format!("{name}_size"));
        out = format!(
            "{}sampler2D {name}_texture, highp vec2 {name}_size{used}{}",
            &out[..at],
            &out[scope..]
        );
    }
    out
}

/// An AM shader body made to compile on strict GLSL ES 1.00 drivers.
fn portable(body: &str) -> String {
    let body = flatten_images(body);
    let mut body = int_builtins(&body, &declarations(&body), 0..body.len());
    for w in RESERVED {
        body = replace_word(&body, w, &format!("mz_{w}"));
    }
    body
}

/// Helpers AM's header provides that effects call without defining (`saturate`), added only
/// when a shader uses one and does not define it itself, and the int built-ins that
/// [`portable`] calls.
fn helpers(body: &str) -> String {
    let mut out = String::new();
    for (_, _, name, def) in INT_FNS {
        if body.contains(&format!("{name}(")) {
            out.push_str(def);
            out.push('\n');
        }
    }
    let defines = |name: &str| {
        ["float ", "vec2 ", "vec3 ", "vec4 "].iter().any(|t| {
            body.contains(&format!("{t}{name}(")) || body.contains(&format!("{t}{name} ("))
        })
    };
    if body.contains("saturate(") && !defines("saturate") {
        for t in ["float", "vec2", "vec3", "vec4"] {
            out.push_str(&format!(
                "{t} saturate({t} x) {{ return clamp(x, 0.0, 1.0); }}\n"
            ));
        }
    }
    out
}

/// The complete fragment shader for `shader` of `def`.
pub fn fragment_source(def: &EffectDef, am: &AmEffect, shader: &AmShader) -> String {
    let mut s = String::from("#version 100\n");
    s.push_str(precision(shader.medium));
    s.push_str(COMMON);
    s.push_str(
        r#"vec4 texture2DCv(sampler2D tex, vec2 position) {
    return texture2D(tex, (vec4(position.xy, 0.0, 1.0) * acVtoRSpace).xy);
}
vec2 getTexSize(vec2 size) {
    return (vec4(size.xy, 0.0, 1.0) * acVtoRSpace).xy;
}
"#,
    );
    uniforms(def, am, &mut s);
    let body = portable(&shader.fragment);
    s.push_str(&helpers(&body));
    s.push_str("#line 1\n");
    s.push_str(&body);
    s.push('\n');
    s
}

/// The vertex shader: the AM header, `vertShaderInit()` feeding the varyings, then the effect's
/// own vertex body or a plain `main`.
pub fn vertex_source(def: &EffectDef, am: &AmEffect, shader: &AmShader) -> String {
    let mut s = String::from("#version 100\nprecision highp float;\nprecision highp int;\n");
    s.push_str(COMMON);
    s.push_str("attribute vec2 a_pos;\n");
    uniforms(def, am, &mut s);
    let flip = if am.flip_y {
        "1.0 - a_pos.y"
    } else {
        "a_pos.y"
    };
    s.push_str(&format!(
        "void vertShaderInit() {{\n    gl_Position = vec4(a_pos * 2.0 - 1.0, 0.0, 1.0);\n    acScreenNorm = vec2(a_pos.x, {flip});\n    acLayerNorm = (vec4(a_pos, 0.0, 1.0) * acScreenToLayer).xy;\n}}\n"
    ));
    match &shader.vertex {
        Some(v) => {
            let body = portable(v);
            s.push_str(&helpers(&body));
            s.push_str("#line 1\n");
            s.push_str(&body);
            s.push('\n');
        }
        None => s.push_str("void main() {\n    vertShaderInit();\n}\n"),
    }
    s
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn int_builtins_become_portable_and_floats_stay() {
        let body = "int from = -max(1,int(radius));\nint n = 4, cap;\nn = min(n, cap);\nfloat d = min(a, max(0.5, b));\nint k = clamp(abs(n - cap) / 30, 1, 3);\nfloat active = 1.0;\nx = activeX * active;";
        let p = portable(body);
        assert!(p.contains("-mzMaxI(1,int(radius))"), "{p}");
        assert!(p.contains("n = mzMinI(n, cap)"), "{p}");
        assert!(p.contains("min(a, max(0.5, b))"), "{p}");
        assert!(p.contains("mzClampI(mzAbsI(n - cap) / 30, 1, 3)"), "{p}");
        assert!(p.contains("float mz_active = 1.0;"), "{p}");
        assert!(p.contains("activeX * mz_active"), "{p}");
        assert!(helpers(&p).contains("int mzMaxI(int a, int b)"));
    }

    #[test]
    fn image_parameters_become_a_sampler_and_a_size() {
        let body = "vec4 sampleImg(AC_ImageInfo img, vec2 uv){ return texture2DCv(img.texture, uv); }\nfloat f(AC_ImageInfo img, vec2 uv, float k){ return sampleImg(img, uv).a * k + img.size.x; }\nvoid main(){ gl_FragColor = vec4(f(src, uv, 2.0)); }";
        let p = portable(body);
        assert!(p.contains("vec4 sampleImg(sampler2D img_texture, highp vec2 img_size, vec2 uv){ return texture2DCv(img_texture, uv); }"), "{p}");
        assert!(
            p.contains("float f(sampler2D img_texture, highp vec2 img_size, vec2 uv, float k)"),
            "{p}"
        );
        assert!(
            p.contains("sampleImg(img_texture, img_size, uv).a * k + img_size.x"),
            "{p}"
        );
        assert!(p.contains("f(src.texture, src.size, uv, 2.0)"), "{p}");
    }

    #[test]
    fn int_builtins_follow_scope() {
        let body = "float f(float s) { return abs(s); }\nvoid main() {\nfloat s = 0.5;\nfor (int s = 0; s < 8; s++) { k = abs(s); }\ng = abs(s);\nint m = 1, n;\nn = min(m, n);\n}";
        let p = portable(body);
        assert!(p.contains("return abs(s)"), "{p}");
        assert!(p.contains("k = mzAbsI(s)"), "{p}");
        assert!(p.contains("g = abs(s)"), "{p}");
        assert!(p.contains("n = mzMinI(m, n)"), "{p}");
    }

    const BLUR: &str = r##"<?xml version='1.0' encoding='UTF-8' ?>
<effect id="com.alightcreative.effects.camera_lens_blur" name="Camera Lens Blur" desc="Blur"
 category="blur" tags="blur,lens" compat="acScreenNorm-y">
<params>
<texture id="inputImg" srcType="content" />
<texture id="h" srcType="buffer" downsample="2" />
<section text="Blur" />
<spinner id="radius" default="12.0" min="0.0" max="200.0" step="0.1" label="Radius" type="percent" ticks="10,20" />
<selector id="quality" style="radio" default="2" label="Quality">
<choice label="Low" value="1" /><choice label="Medium" value="2" /><choice label="High" value="3" enableTargets="radius" />
</selector>
<color id="tint" default="#80FF0000" label="Tint" alpha="true" />
<point id="center" default="960,540" label="Center" />
<switch id="on" default="true" label="On" enableTargets="radius,tint" />
<xyz id="rotate" label="Rotation" type="rotate" />
</params>
<passes><pass target="h" /><pass target="h" effect="com.alightcreative.effects.gaussianblur"><float id="strength" value="0.5" /></pass><pass /></passes>
<shader type="fragment" precision="high"><![CDATA[void main(){ gl_FragColor = texture2DCv(inputImg.texture, acScreenNorm) * radius; }]]></shader>
</effect>"##;

    #[test]
    fn reads_params_passes_and_shaders() {
        let d = parse(BLUR, "effects/camera_lens_blur.xml").unwrap();
        let am = d.am.as_ref().unwrap();
        assert_eq!(d.name, "Camera Lens Blur");
        assert_eq!(d.tags, ["blur", "lens"]);
        assert!(am.flip_y);
        assert_eq!(am.textures.len(), 2);
        assert_eq!(am.textures[1].downsample, 2.0);
        assert_eq!(am.passes.len(), 3);
        assert_eq!(am.passes[1].values, [("strength".to_owned(), 0.5)]);
        let names: Vec<&str> = d.params.iter().map(|p| p.name.as_str()).collect();
        assert_eq!(
            names,
            ["_label1", "radius", "quality", "tint", "center", "on", "rotate"]
        );
        let radius = d.param("radius").unwrap();
        assert_eq!(radius.ui.display, Display::Percent);
        assert_eq!(radius.ui.ticks, [10.0, 20.0]);
        match &d.param("quality").unwrap().kind {
            ParamKind::Choice {
                default,
                values,
                targets,
                ..
            } => {
                assert_eq!(*default, 1);
                assert_eq!(values, &[1, 2, 3]);
                assert_eq!(targets[2], ["radius"]);
            }
            k => panic!("{k:?}"),
        }
        assert_eq!(
            d.param("tint").unwrap().kind,
            ParamKind::Color {
                default: [1.0, 0.0, 0.0, 128.0 / 255.0],
                alpha: true
            }
        );
        assert_eq!(d.param("on").unwrap().ui.targets, ["radius", "tint"]);
        let fs = fragment_source(&d, am, am.shader(0).unwrap());
        assert!(fs.starts_with("#version 100"));
        assert!(fs.contains("uniform AC_ImageInfo inputImg;"));
        assert!(fs.contains("uniform highp float radius;"));
        assert!(fs.contains("uniform highp int quality;"));
        assert!(fs.contains("uniform highp vec3 rotate;"));
        let vs = vertex_source(&d, am, am.shader(0).unwrap());
        assert!(vs.contains("acScreenNorm = vec2(a_pos.x, 1.0 - a_pos.y);"));
    }

    #[test]
    fn hides_effects_with_nothing_to_run() {
        let bare = BLUR.replace("type=\"fragment\"", "type=\"vertex\"");
        assert!(parse(&bare, "x.xml").unwrap().hidden);
        assert!(!parse(BLUR, "x.xml").unwrap().hidden);
        assert!(parse("<scene/>", "x.xml").is_err());
    }
}
