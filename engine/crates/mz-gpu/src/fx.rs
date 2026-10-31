//! Image passes on render targets: Gaussian blur, jump-flood distance fields, and the composite
//! passes built on them (tinted alpha for shadows and glows, borders, shadow spread).
//!
//! Every pass works in GL texture orientation (render targets are stored bottom-up) and binds its
//! own target, so callers rebind theirs afterwards. Results are deterministic for a given input
//! and size: the same passes run in preview and export, only at different resolutions.

use glow::HasContext;

use crate::gpu::{Gpu, GpuError};
use crate::program::ProgramId;
use crate::texture::{Format, RenderTarget, Texture};

/// Largest Gaussian sigma (in texels) a single pass handles; bigger blurs downsample first.
const MAX_PASS_SIGMA: f32 = 4.0;

/// Full-target pass: the unit square covers the target, `v_uv` follows GL orientation.
pub const FULLSCREEN_VS: &str = FX_VS;
const FX_VS: &str = r#"#version 300 es
layout(location = 0) in vec2 a_pos;
out vec2 v_uv;
void main() {
    gl_Position = vec4(a_pos * 2.0 - 1.0, 0.0, 1.0);
    v_uv = a_pos;
}
"#;

const COPY_FS: &str = r#"#version 300 es
precision highp float;
uniform sampler2D u_tex;
in vec2 v_uv;
out vec4 o_color;
void main() {
    o_color = texture(u_tex, v_uv);
}
"#;

const BLUR_FS: &str = r#"#version 300 es
precision highp float;
uniform sampler2D u_tex;
uniform vec2 u_step;
uniform float u_sigma;
uniform int u_radius;
in vec2 v_uv;
out vec4 o_color;
void main() {
    vec4 acc = vec4(0.0);
    float wsum = 0.0;
    float k = -0.5 / (u_sigma * u_sigma);
    for (int i = -u_radius; i <= u_radius; i++) {
        float w = exp(k * float(i * i));
        acc += texture(u_tex, v_uv + u_step * float(i)) * w;
        wsum += w;
    }
    o_color = acc / wsum;
}
"#;

/// Shared GLSL for nearest-seed maps: texel coordinates packed 16 bits per axis into RGBA8, so
/// the result is exact and identical on every GPU (no float render targets needed).
const SEED_LIB: &str = r#"
vec4 encode_seed(ivec2 c) {
    return vec4(float(c.x >> 8), float(c.x & 255), float(c.y >> 8), float(c.y & 255)) / 255.0;
}
const vec4 NO_SEED = vec4(1.0);
bool decode_seed(vec4 t, out ivec2 c) {
    ivec4 v = ivec4(round(t * 255.0));
    c = ivec2(v.r * 256 + v.g, v.b * 256 + v.a);
    return v != ivec4(255);
}
"#;

const SEED_INIT_FS: &str = r#"
uniform sampler2D u_src;
uniform bool u_inside;
out vec4 o_color;
void main() {
    ivec2 p = ivec2(gl_FragCoord.xy);
    bool inside = texelFetch(u_src, p, 0).a >= 0.5;
    o_color = inside == u_inside ? encode_seed(p) : NO_SEED;
}
"#;

const SEED_STEP_FS: &str = r#"
uniform sampler2D u_seeds;
uniform int u_step;
out vec4 o_color;
void main() {
    ivec2 p = ivec2(gl_FragCoord.xy);
    ivec2 size = textureSize(u_seeds, 0);
    vec4 best = NO_SEED;
    float best_d = 1e20;
    for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
            ivec2 q = p + ivec2(dx, dy) * u_step;
            if (q.x < 0 || q.y < 0 || q.x >= size.x || q.y >= size.y) continue;
            vec4 t = texelFetch(u_seeds, q, 0);
            ivec2 s;
            if (!decode_seed(t, s)) continue;
            vec2 d = vec2(s - p);
            float dd = dot(d, d);
            if (dd < best_d) {
                best_d = dd;
                best = t;
            }
        }
    }
    o_color = best;
}
"#;

/// Signed distance (texels, positive outside the shape) from the source alpha and its seed maps.
/// Edge texels use their partial alpha for a smooth, antialiased boundary.
const SDF_LIB: &str = r#"
uniform sampler2D u_src;
uniform sampler2D u_in_seeds;
uniform sampler2D u_out_seeds;
float signed_distance(ivec2 p) {
    float a = texelFetch(u_src, p, 0).a;
    bool inside = a >= 0.5;
    ivec2 s;
    vec4 t = inside ? texelFetch(u_out_seeds, p, 0) : texelFetch(u_in_seeds, p, 0);
    if (!decode_seed(t, s)) {
        return inside ? -1e4 : 1e4;
    }
    float d = distance(vec2(p), vec2(s)) - 0.5;
    float sd = inside ? -d : d;
    if (abs(sd) <= 0.5 && a > 0.0 && a < 1.0) sd = 0.5 - a;
    return sd;
}
"#;

const SPREAD_FS: &str = r#"
uniform float u_spread;
out vec4 o_color;
void main() {
    float sd = signed_distance(ivec2(gl_FragCoord.xy));
    o_color = vec4(clamp(u_spread - sd + 0.5, 0.0, 1.0));
}
"#;

/// Draws a band of the distance field (a border) through the regular quad transform.
const BORDER_VS: &str = r#"#version 300 es
layout(location = 0) in vec2 a_pos;
uniform mat3 u_xf;
uniform vec2 u_target;
out vec2 v_uv;
void main() {
    vec3 p = u_xf * vec3(a_pos, 1.0);
    vec2 ndc = p.xy / u_target * 2.0 - 1.0;
    gl_Position = vec4(ndc.x, -ndc.y, 0.0, 1.0);
    v_uv = vec2(a_pos.x, 1.0 - a_pos.y);
}
"#;

const BORDER_FS: &str = r#"
uniform vec2 u_band;
uniform vec2 u_feather;
uniform vec4 u_color;
in vec2 v_uv;
out vec4 o_color;
void main() {
    ivec2 size = textureSize(u_src, 0);
    ivec2 p = clamp(ivec2(v_uv * vec2(size)), ivec2(0), size - 1);
    float sd = signed_distance(p);
    float lo = clamp((sd - u_band.x + 0.5) / max(u_feather.x, 1.0), 0.0, 1.0);
    float hi = clamp((u_band.y - sd + 0.5) / max(u_feather.y, 1.0), 0.0, 1.0);
    o_color = u_color * (lo * hi);
}
"#;

/// A texture through a homography (3D layers seen by a camera). `w` carries the depth so the GPU
/// interpolates texture coordinates perspective-correctly.
const PROJECTIVE_VS: &str = r#"#version 300 es
layout(location = 0) in vec2 a_pos;
uniform mat3 u_h;
uniform vec2 u_target;
out vec2 v_uv;
void main() {
    vec3 p = u_h * vec3(a_pos, 1.0);
    gl_Position = vec4(2.0 * p.x / u_target.x - p.z, -(2.0 * p.y / u_target.y - p.z), 0.0, p.z);
    v_uv = vec2(a_pos.x, 1.0 - a_pos.y);
}
"#;

/// Fog mixes the layer toward a colour, keeping its coverage.
const PROJECTIVE_FS: &str = r#"#version 300 es
precision highp float;
uniform sampler2D u_tex;
uniform vec4 u_tint;
uniform vec4 u_fog;
uniform float u_fog_amount;
in vec2 v_uv;
out vec4 o_color;
void main() {
    vec4 c = texture(u_tex, v_uv) * u_tint;
    c.rgb = mix(c.rgb, u_fog.rgb * c.a, u_fog_amount);
    o_color = c;
}
"#;

/// Alpha of a texture as coverage for a solid colour (shadows, glows), with a gain.
const ALPHA_TINT_FS: &str = r#"#version 300 es
precision highp float;
uniform sampler2D u_tex;
uniform vec4 u_color;
uniform float u_gain;
in vec2 v_uv;
out vec4 o_color;
void main() {
    float a = min(texture(u_tex, v_uv).a * u_gain, 1.0);
    o_color = u_color * a;
}
"#;

fn fs(body: &str, libs: &[&str]) -> String {
    let mut s = String::from("#version 300 es\nprecision highp float;\nprecision highp int;\n");
    for l in libs {
        s.push_str(l);
    }
    s.push_str(body);
    s
}

/// A uniform value for [`Gpu::effect_pass`].
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Uniform {
    F(f32),
    I(i32),
    B(bool),
    V2([f32; 2]),
    V3([f32; 3]),
    V4([f32; 4]),
    /// Column-major.
    M3([f32; 9]),
    /// Column-major.
    M4([f32; 16]),
}

/// A framebuffer to copy from.
#[derive(Clone, Copy)]
pub enum Surface<'a> {
    Msaa(&'a crate::MsaaTarget),
    Target(&'a RenderTarget),
    /// The window's default framebuffer.
    Window,
}

/// Blend modes that need the backdrop, numbered for [`Gpu::blend_with_backdrop`].
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(i32)]
pub enum ShaderBlend {
    ColorBurn = 1,
    LinearBurn = 2,
    DarkerColor = 3,
    ColorDodge = 4,
    LighterColor = 5,
    Overlay = 6,
    SoftLight = 7,
    HardLight = 8,
    VividLight = 9,
    LinearLight = 10,
    PinLight = 11,
    HardMix = 12,
    Difference = 13,
    Exclusion = 14,
    Subtract = 15,
    Divide = 16,
    Hue = 17,
    Saturation = 18,
    Color = 19,
    Luminosity = 20,
    Darken = 21,
    Lighten = 22,
    Multiply = 23,
}

/// Blends a premultiplied layer over a backdrop with W3C compositing formulas: the mode mixes
/// colours where both are present, source-over everywhere else.
const BLEND_FS: &str = r#"#version 300 es
precision highp float;
uniform sampler2D u_layer;
uniform sampler2D u_back;
uniform int u_mode;
uniform float u_opacity;
in vec2 v_uv;
out vec4 o_color;
float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }
vec3 clip_color(vec3 c) {
    float l = lum(c), n = min(c.r, min(c.g, c.b)), x = max(c.r, max(c.g, c.b));
    if (n < 0.0) c = l + (c - l) * l / max(l - n, 1e-6);
    if (x > 1.0) c = l + (c - l) * (1.0 - l) / max(x - l, 1e-6);
    return c;
}
vec3 set_lum(vec3 c, float l) { return clip_color(c + (l - lum(c))); }
float sat(vec3 c) { return max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)); }
vec3 set_sat(vec3 c, float s) {
    float mx = max(c.r, max(c.g, c.b)), mn = min(c.r, min(c.g, c.b));
    return mx > mn ? (c - mn) * s / (mx - mn) : vec3(0.0);
}
float burn(float b, float s) { return b >= 1.0 ? 1.0 : s <= 0.0 ? 0.0 : 1.0 - min(1.0, (1.0 - b) / s); }
float dodge(float b, float s) { return b <= 0.0 ? 0.0 : s >= 1.0 ? 1.0 : min(1.0, b / (1.0 - s)); }
float soft(float b, float s) {
    if (s <= 0.5) return b - (1.0 - 2.0 * s) * b * (1.0 - b);
    float d = b <= 0.25 ? ((16.0 * b - 12.0) * b + 4.0) * b : sqrt(b);
    return b + (2.0 * s - 1.0) * (d - b);
}
float hard(float b, float s) { return s <= 0.5 ? b * 2.0 * s : 1.0 - (1.0 - b) * (1.0 - (2.0 * s - 1.0)); }
float vivid(float b, float s) { return s <= 0.5 ? burn(b, 2.0 * s) : dodge(b, 2.0 * s - 1.0); }
float pin(float b, float s) { return s <= 0.5 ? min(b, 2.0 * s) : max(b, 2.0 * s - 1.0); }
vec3 mixfn(vec3 b, vec3 s) {
    if (u_mode == 1) return vec3(burn(b.r, s.r), burn(b.g, s.g), burn(b.b, s.b));
    if (u_mode == 2) return max(b + s - 1.0, 0.0);
    if (u_mode == 3) return lum(s) < lum(b) ? s : b;
    if (u_mode == 4) return vec3(dodge(b.r, s.r), dodge(b.g, s.g), dodge(b.b, s.b));
    if (u_mode == 5) return lum(s) > lum(b) ? s : b;
    if (u_mode == 6) return vec3(hard(s.r, b.r), hard(s.g, b.g), hard(s.b, b.b));
    if (u_mode == 7) return vec3(soft(b.r, s.r), soft(b.g, s.g), soft(b.b, s.b));
    if (u_mode == 8) return vec3(hard(b.r, s.r), hard(b.g, s.g), hard(b.b, s.b));
    if (u_mode == 9) return vec3(vivid(b.r, s.r), vivid(b.g, s.g), vivid(b.b, s.b));
    if (u_mode == 10) return clamp(b + 2.0 * s - 1.0, 0.0, 1.0);
    if (u_mode == 11) return vec3(pin(b.r, s.r), pin(b.g, s.g), pin(b.b, s.b));
    if (u_mode == 12) return step(1.0, b + s);
    if (u_mode == 13) return abs(b - s);
    if (u_mode == 14) return b + s - 2.0 * b * s;
    if (u_mode == 15) return max(b - s, 0.0);
    if (u_mode == 16) return vec3(s.r > 0.0 ? min(b.r / s.r, 1.0) : 1.0, s.g > 0.0 ? min(b.g / s.g, 1.0) : 1.0, s.b > 0.0 ? min(b.b / s.b, 1.0) : 1.0);
    if (u_mode == 17) return set_lum(set_sat(s, sat(b)), lum(b));
    if (u_mode == 18) return set_lum(set_sat(b, sat(s)), lum(b));
    if (u_mode == 19) return set_lum(s, lum(b));
    if (u_mode == 20) return set_lum(b, lum(s));
    if (u_mode == 21) return min(b, s);
    if (u_mode == 22) return max(b, s);
    if (u_mode == 23) return b * s;
    return s;
}
void main() {
    vec4 s = texture(u_layer, v_uv) * u_opacity;
    vec4 b = texture(u_back, v_uv);
    vec3 sc = s.a > 0.0 ? s.rgb / s.a : vec3(0.0);
    vec3 bc = b.a > 0.0 ? b.rgb / b.a : vec3(0.0);
    vec3 m = clamp(mixfn(bc, sc), 0.0, 1.0);
    // Porter-Duff source-over with the blended colour where both overlap.
    float a = s.a + b.a * (1.0 - s.a);
    vec3 rgb = s.rgb * (1.0 - b.a) + b.rgb * (1.0 - s.a) + s.a * b.a * m;
    o_color = vec4(rgb, a);
}
"#;

/// Nearest inside and outside texel for every texel of a shape's alpha (jump flooding).
pub struct SeedMaps {
    pub inside: RenderTarget,
    pub outside: RenderTarget,
}

/// A border band in distance-field texels: `band` is `(from, to)` measured outward from the
/// shape edge (negative is inside), `feather` the soft-edge width at each end.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct BorderBand {
    pub band: (f32, f32),
    pub feather: (f32, f32),
}

impl Gpu {
    fn fx_program(&mut self, key: &str, vs: &str, fs_src: &str) -> Result<ProgramId, GpuError> {
        self.program(key, vs, fs_src)
    }

    /// Binds `dst`, sets up `pid` and runs it over the whole target.
    fn run_pass(
        &mut self,
        pid: ProgramId,
        dst: &RenderTarget,
        inputs: &[(&str, &Texture)],
        uniforms: impl FnOnce(&glow::Context, &mut dyn FnMut(&str) -> Option<glow::UniformLocation>),
    ) {
        self.bind_target(Some(dst), (dst.width(), dst.height()));
        let quad_vao = self.quad_vao_raw();
        let (gl, prog) = self.gl_and_program(pid);
        unsafe {
            gl.disable(glow::BLEND);
            gl.use_program(Some(prog.raw));
            for (unit, (name, tex)) in inputs.iter().enumerate() {
                gl.active_texture(glow::TEXTURE0 + unit as u32);
                gl.bind_texture(glow::TEXTURE_2D, Some(tex.raw));
                let loc = prog.uniform(gl, name);
                gl.uniform_1_i32(loc.as_ref(), unit as i32);
            }
            let mut loc = |n: &str| prog.uniform(gl, n);
            uniforms(gl, &mut loc);
            gl.bind_vertex_array(Some(quad_vao));
            gl.draw_arrays(glow::TRIANGLE_STRIP, 0, 4);
            gl.active_texture(glow::TEXTURE0);
        }
    }

    /// Copies `src` into a new target of `w`×`h` with bilinear filtering.
    pub fn resample(&mut self, src: &Texture, w: u32, h: u32) -> Result<RenderTarget, GpuError> {
        let pid = self.fx_program("mz.fx.copy", FX_VS, COPY_FS)?;
        let dst = self.acquire_target(w, h, Format::Rgba8)?;
        self.run_pass(pid, &dst, &[("u_tex", src)], |_, _| {});
        Ok(dst)
    }

    /// Gaussian blur of a render-target texture with standard deviation `sigma` texels. Large
    /// blurs run on a downsampled copy, so the result may be smaller than `src`; draw it stretched
    /// over the same area. Release the result with [`Gpu::release_target`].
    pub fn blur(&mut self, src: &Texture, sigma: f32) -> Result<RenderTarget, GpuError> {
        let (mut w, mut h) = (src.width, src.height);
        let mut current: Option<RenderTarget> = None;
        let mut s = sigma.max(0.0);
        while s > MAX_PASS_SIGMA && w > 8 && h > 8 {
            w = w.div_ceil(2);
            h = h.div_ceil(2);
            s /= 2.0;
            let input = current.as_ref().map_or(src, |t| &t.texture).clone();
            let next = self.resample(&input, w, h)?;
            if let Some(old) = current.replace(next) {
                self.release_target(old);
            }
        }
        let input = match &current {
            Some(t) => t.texture.clone(),
            None => src.clone(),
        };
        if s < 0.3 {
            return match current {
                Some(t) => Ok(t),
                None => self.resample(src, w, h),
            };
        }
        let pid = self.fx_program("mz.fx.blur", FX_VS, BLUR_FS)?;
        let radius = (s * 3.0).ceil() as i32;
        let tmp = self.acquire_target(w, h, Format::Rgba8)?;
        let out = self.acquire_target(w, h, Format::Rgba8)?;
        for (from, to, step) in [
            (&input, &tmp, [1.0 / w as f32, 0.0]),
            (&tmp.texture, &out, [0.0, 1.0 / h as f32]),
        ] {
            self.run_pass(pid, to, &[("u_tex", from)], |gl, loc| unsafe {
                gl.uniform_2_f32_slice(loc("u_step").as_ref(), &step);
                gl.uniform_1_f32(loc("u_sigma").as_ref(), s);
                gl.uniform_1_i32(loc("u_radius").as_ref(), radius);
            });
        }
        self.release_target(tmp);
        if let Some(t) = current {
            self.release_target(t);
        }
        Ok(out)
    }

    /// Nearest-seed maps of `src`'s alpha (threshold 0.5), for distance-based borders and spread.
    pub fn seed_maps(&mut self, src: &Texture) -> Result<SeedMaps, GpuError> {
        let init = self.fx_program("mz.fx.seed.init", FX_VS, &fs(SEED_INIT_FS, &[SEED_LIB]))?;
        let step = self.fx_program("mz.fx.seed.step", FX_VS, &fs(SEED_STEP_FS, &[SEED_LIB]))?;
        let (w, h) = (src.width, src.height);
        let mut maps = Vec::new();
        for inside in [true, false] {
            let mut a = self.acquire_target(w, h, Format::Rgba8)?;
            let mut b = self.acquire_target(w, h, Format::Rgba8)?;
            self.run_pass(init, &a, &[("u_src", src)], |gl, loc| unsafe {
                gl.uniform_1_i32(loc("u_inside").as_ref(), inside as i32);
            });
            // Halving steps from the largest power of two below the size, then one extra pass of
            // step 1 (JFA+1), which fixes most of plain jump flooding's errors.
            let mut k = w.max(h).next_power_of_two() / 2;
            let mut steps = Vec::new();
            while k >= 1 {
                steps.push(k);
                k /= 2;
            }
            steps.push(1);
            for s in steps {
                self.run_pass(step, &b, &[("u_seeds", &a.texture)], |gl, loc| unsafe {
                    gl.uniform_1_i32(loc("u_step").as_ref(), s as i32);
                });
                std::mem::swap(&mut a, &mut b);
            }
            self.release_target(b);
            maps.push(a);
        }
        let outside = maps.pop().unwrap();
        let inside = maps.pop().unwrap();
        Ok(SeedMaps { inside, outside })
    }

    /// Runs a custom fragment shader (`fs`, compiled once per `key` with [`FULLSCREEN_VS`]) over
    /// all of `dst`, with the named textures bound and uniforms set. Blending is off.
    pub fn effect_pass(
        &mut self,
        key: &str,
        fs_src: &str,
        dst: &RenderTarget,
        textures: &[(&str, &Texture)],
        uniforms: &[(&str, Uniform)],
    ) -> Result<(), GpuError> {
        self.effect_pass_vs(key, FX_VS, fs_src, dst, textures, uniforms)
    }

    /// [`Gpu::effect_pass`] with its own vertex shader (any GLSL ES version; the quad's corner
    /// arrives in attribute `a_pos`, 0..1).
    pub fn effect_pass_vs(
        &mut self,
        key: &str,
        vs_src: &str,
        fs_src: &str,
        dst: &RenderTarget,
        textures: &[(&str, &Texture)],
        uniforms: &[(&str, Uniform)],
    ) -> Result<(), GpuError> {
        let pid = self.fx_program(key, vs_src, fs_src)?;
        self.run_pass(pid, dst, textures, |gl, loc| unsafe {
            for (name, u) in uniforms {
                let l = loc(name);
                match *u {
                    Uniform::F(v) => gl.uniform_1_f32(l.as_ref(), v),
                    Uniform::I(v) => gl.uniform_1_i32(l.as_ref(), v),
                    Uniform::B(v) => gl.uniform_1_i32(l.as_ref(), v as i32),
                    Uniform::V2(v) => gl.uniform_2_f32_slice(l.as_ref(), &v),
                    Uniform::V3(v) => gl.uniform_3_f32_slice(l.as_ref(), &v),
                    Uniform::V4(v) => gl.uniform_4_f32_slice(l.as_ref(), &v),
                    Uniform::M3(v) => gl.uniform_matrix_3_f32_slice(l.as_ref(), false, &v),
                    Uniform::M4(v) => gl.uniform_matrix_4_f32_slice(l.as_ref(), false, &v),
                }
            }
        });
        self.check_error(key)
    }

    /// Copies the region `rect` (`x, y, w, h` in top-down pixels of `from`, whose size is
    /// `from_size`) into a new target, resolving multisampling. Parts outside `from` are left
    /// transparent.
    pub fn copy_region(
        &mut self,
        from: Surface<'_>,
        from_size: (u32, u32),
        rect: (i32, i32, u32, u32),
    ) -> Result<RenderTarget, GpuError> {
        let (x, y, w, h) = rect;
        let dst = self.acquire_target(w, h, Format::Rgba8)?;
        self.bind_target(Some(&dst), (w, h));
        self.clear([0.0; 4]);
        // Intersect with the source, in GL's bottom-up coordinates.
        let (fw, fh) = (from_size.0 as i32, from_size.1 as i32);
        let sx0 = x.max(0);
        let sx1 = (x + w as i32).min(fw);
        let sy0 = y.max(0);
        let sy1 = (y + h as i32).min(fh);
        if sx1 > sx0 && sy1 > sy0 {
            let (gy0, gy1) = (fh - sy1, fh - sy0);
            // GLES 3 resolves multisampling only between identical rectangles: resolve the region
            // in place into a full-size target first, then copy it out like any other surface.
            let resolved = match from {
                Surface::Msaa(m) => {
                    let full = self.acquire_target(from_size.0, from_size.1, Format::Rgba8)?;
                    let gl = self.gl();
                    unsafe {
                        gl.bind_framebuffer(glow::READ_FRAMEBUFFER, Some(m.fbo));
                        gl.bind_framebuffer(glow::DRAW_FRAMEBUFFER, Some(full.fbo));
                        gl.blit_framebuffer(
                            sx0,
                            gy0,
                            sx1,
                            gy1,
                            sx0,
                            gy0,
                            sx1,
                            gy1,
                            glow::COLOR_BUFFER_BIT,
                            glow::NEAREST,
                        );
                    }
                    Some(full)
                }
                _ => None,
            };
            let read = match (&resolved, from) {
                (Some(full), _) => Some(full.fbo),
                (None, Surface::Target(t)) => Some(t.fbo),
                _ => None,
            };
            let gl = self.gl();
            unsafe {
                gl.bind_framebuffer(glow::READ_FRAMEBUFFER, read);
                gl.bind_framebuffer(glow::DRAW_FRAMEBUFFER, Some(dst.fbo));
                // Source rows flip (top-down rect → GL), destination rows too (dst is bottom-up).
                let (dx0, dx1) = (sx0 - x, sx1 - x);
                let (dy0, dy1) = (h as i32 - (sy1 - y), h as i32 - (sy0 - y));
                gl.blit_framebuffer(
                    sx0,
                    gy0,
                    sx1,
                    gy1,
                    dx0,
                    dy0,
                    dx1,
                    dy1,
                    glow::COLOR_BUFFER_BIT,
                    glow::NEAREST,
                );
                gl.bind_framebuffer(glow::FRAMEBUFFER, Some(dst.fbo));
            }
            if let Some(full) = resolved {
                self.release_target(full);
            }
        }
        self.check_error("copy_region")?;
        Ok(dst)
    }

    /// `layer` (premultiplied, scaled by `opacity`) blended over `backdrop` (same size) with a
    /// shader blend mode, as a new target.
    pub fn blend_with_backdrop(
        &mut self,
        layer: &Texture,
        backdrop: &Texture,
        mode: ShaderBlend,
        opacity: f32,
    ) -> Result<RenderTarget, GpuError> {
        let dst = self.acquire_target(layer.width, layer.height, Format::Rgba8)?;
        self.effect_pass(
            "mz.fx.blend",
            BLEND_FS,
            &dst,
            &[("u_layer", layer), ("u_back", backdrop)],
            &[
                ("u_mode", Uniform::I(mode as i32)),
                ("u_opacity", Uniform::F(opacity)),
            ],
        )?;
        Ok(dst)
    }

    pub fn release_seed_maps(&mut self, m: SeedMaps) {
        self.release_target(m.inside);
        self.release_target(m.outside);
    }

    /// `src`'s shape grown (or shrunk, when negative) by `spread` texels, as white coverage.
    pub fn spread(
        &mut self,
        src: &Texture,
        seeds: &SeedMaps,
        spread: f32,
    ) -> Result<RenderTarget, GpuError> {
        let pid = self.fx_program("mz.fx.spread", FX_VS, &fs(SPREAD_FS, &[SEED_LIB, SDF_LIB]))?;
        let dst = self.acquire_target(src.width, src.height, Format::Rgba8)?;
        let inputs = [
            ("u_src", src),
            ("u_in_seeds", &seeds.inside.texture),
            ("u_out_seeds", &seeds.outside.texture),
        ];
        self.run_pass(pid, &dst, &inputs, |gl, loc| unsafe {
            gl.uniform_1_f32(loc("u_spread").as_ref(), spread);
        });
        Ok(dst)
    }

    /// Draws a border band of `src`'s shape into the bound target. `transform` places the unit
    /// square like [`QuadDraw::transform`](crate::QuadDraw); `rgba` is premultiplied.
    pub fn draw_border(
        &mut self,
        src: &Texture,
        seeds: &SeedMaps,
        transform: [f32; 6],
        band: BorderBand,
        rgba: [f32; 4],
    ) -> Result<(), GpuError> {
        let pid = self.fx_program(
            "mz.fx.border",
            BORDER_VS,
            &fs(BORDER_FS, &[SEED_LIB, SDF_LIB]),
        )?;
        let target = self.target_size();
        let quad_vao = self.quad_vao_raw();
        let (gl, prog) = self.gl_and_program(pid);
        unsafe {
            gl.use_program(Some(prog.raw));
            for (unit, (name, tex)) in [
                ("u_src", src),
                ("u_in_seeds", &seeds.inside.texture),
                ("u_out_seeds", &seeds.outside.texture),
            ]
            .iter()
            .enumerate()
            {
                gl.active_texture(glow::TEXTURE0 + unit as u32);
                gl.bind_texture(glow::TEXTURE_2D, Some(tex.raw));
                gl.uniform_1_i32(prog.uniform(gl, name).as_ref(), unit as i32);
            }
            let t = transform;
            let m = [t[0], t[1], 0.0, t[2], t[3], 0.0, t[4], t[5], 1.0];
            gl.uniform_matrix_3_f32_slice(prog.uniform(gl, "u_xf").as_ref(), false, &m);
            gl.uniform_2_f32(
                prog.uniform(gl, "u_target").as_ref(),
                target.0 as f32,
                target.1 as f32,
            );
            gl.uniform_2_f32(
                prog.uniform(gl, "u_band").as_ref(),
                band.band.0,
                band.band.1,
            );
            gl.uniform_2_f32(
                prog.uniform(gl, "u_feather").as_ref(),
                band.feather.0,
                band.feather.1,
            );
            gl.uniform_4_f32_slice(prog.uniform(gl, "u_color").as_ref(), &rgba);
            gl.active_texture(glow::TEXTURE0);
        }
        self.apply_blend_pub(crate::BlendState::Over);
        unsafe {
            let gl = self.gl();
            gl.bind_vertex_array(Some(quad_vao));
            gl.draw_arrays(glow::TRIANGLE_STRIP, 0, 4);
        }
        Ok(())
    }

    /// Draws a render-target texture through `h`, a homography taking the unit square (0..1,
    /// y down) to target pixels (row-major `[a b c; d e f; g h i]`), blended source-over.
    /// `fog` (straight RGB) is mixed in by `fog_amount`.
    pub fn draw_quad_projective(
        &mut self,
        tex: &Texture,
        h: [f32; 9],
        tint: [f32; 4],
        fog: [f32; 3],
        fog_amount: f32,
    ) -> Result<(), GpuError> {
        let pid = self.fx_program("mz.fx.projective", PROJECTIVE_VS, PROJECTIVE_FS)?;
        let target = self.target_size();
        let quad_vao = self.quad_vao_raw();
        let (gl, prog) = self.gl_and_program(pid);
        unsafe {
            gl.use_program(Some(prog.raw));
            gl.active_texture(glow::TEXTURE0);
            gl.bind_texture(glow::TEXTURE_2D, Some(tex.raw));
            gl.uniform_1_i32(prog.uniform(gl, "u_tex").as_ref(), 0);
            // GL matrices are column-major: transpose the row-major homography.
            let m = [h[0], h[3], h[6], h[1], h[4], h[7], h[2], h[5], h[8]];
            gl.uniform_matrix_3_f32_slice(prog.uniform(gl, "u_h").as_ref(), false, &m);
            gl.uniform_2_f32(
                prog.uniform(gl, "u_target").as_ref(),
                target.0 as f32,
                target.1 as f32,
            );
            gl.uniform_4_f32_slice(prog.uniform(gl, "u_tint").as_ref(), &tint);
            gl.uniform_4_f32_slice(
                prog.uniform(gl, "u_fog").as_ref(),
                &[fog[0], fog[1], fog[2], 1.0],
            );
            gl.uniform_1_f32(prog.uniform(gl, "u_fog_amount").as_ref(), fog_amount);
        }
        self.apply_blend_pub(crate::BlendState::Over);
        unsafe {
            let gl = self.gl();
            gl.bind_vertex_array(Some(quad_vao));
            gl.draw_arrays(glow::TRIANGLE_STRIP, 0, 4);
        }
        Ok(())
    }

    /// Draws `tex`'s alpha (times `gain`, capped at 1) as coverage of the premultiplied `rgba`
    /// into the bound target; `tex` must be a render target (bottom-up) texture.
    pub fn draw_alpha_tint(
        &mut self,
        tex: &Texture,
        transform: [f32; 6],
        rgba: [f32; 4],
        gain: f32,
    ) -> Result<(), GpuError> {
        let pid = self.fx_program("mz.fx.alpha_tint", BORDER_VS, ALPHA_TINT_FS)?;
        let target = self.target_size();
        let quad_vao = self.quad_vao_raw();
        let (gl, prog) = self.gl_and_program(pid);
        unsafe {
            gl.use_program(Some(prog.raw));
            gl.active_texture(glow::TEXTURE0);
            gl.bind_texture(glow::TEXTURE_2D, Some(tex.raw));
            gl.uniform_1_i32(prog.uniform(gl, "u_tex").as_ref(), 0);
            let t = transform;
            let m = [t[0], t[1], 0.0, t[2], t[3], 0.0, t[4], t[5], 1.0];
            gl.uniform_matrix_3_f32_slice(prog.uniform(gl, "u_xf").as_ref(), false, &m);
            gl.uniform_2_f32(
                prog.uniform(gl, "u_target").as_ref(),
                target.0 as f32,
                target.1 as f32,
            );
            gl.uniform_4_f32_slice(prog.uniform(gl, "u_color").as_ref(), &rgba);
            gl.uniform_1_f32(prog.uniform(gl, "u_gain").as_ref(), gain);
        }
        self.apply_blend_pub(crate::BlendState::Over);
        unsafe {
            let gl = self.gl();
            gl.bind_vertex_array(Some(quad_vao));
            gl.draw_arrays(glow::TRIANGLE_STRIP, 0, 4);
        }
        Ok(())
    }
}
