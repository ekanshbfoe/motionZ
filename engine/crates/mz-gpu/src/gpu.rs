use std::collections::HashMap;
use std::ffi::c_void;

use glow::HasContext;

use crate::program::{compile, Program, ProgramId};
use crate::texture::{new_texture, Format, RenderTarget, Texture};

#[derive(Debug)]
pub enum GpuError {
    Egl(String),
    Gl(String),
    Unsupported(String),
}

impl std::fmt::Display for GpuError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            GpuError::Egl(m) => write!(f, "EGL: {m}"),
            GpuError::Gl(m) => write!(f, "GL: {m}"),
            GpuError::Unsupported(m) => write!(f, "unsupported: {m}"),
        }
    }
}

impl std::error::Error for GpuError {}

/// What this GPU can do (feeds the device profile, ADR-0011).
#[derive(Clone, Debug, PartialEq)]
pub struct Caps {
    pub vendor: String,
    pub renderer: String,
    pub version: String,
    pub max_texture_size: u32,
    pub max_renderbuffer_size: u32,
    pub max_samples: u32,
    /// Can render into RGBA16F textures.
    pub half_float_targets: bool,
    /// `highp` floats are available in fragment shaders.
    pub fragment_highp: bool,
    /// `GL_OES_EGL_image_external_essl3`: zero-copy decoder frames.
    pub external_images: bool,
    /// Shader framebuffer fetch (cheap backdrop reads for blend modes).
    pub framebuffer_fetch: bool,
    pub extensions: Vec<String>,
}

/// Fixed-function blending for premultiplied colour.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum BlendState {
    /// Overwrite the destination.
    Replace,
    /// Premultiplied source-over.
    Over,
    /// Additive (linear dodge).
    Add,
    /// Multiply, keeping uncovered areas.
    Multiply,
    Screen,
    /// Keep the destination only where the source is opaque (mask).
    DestinationIn,
    /// Cut the source's shape out of the destination.
    DestinationOut,
    /// Keep the source only where the destination is opaque, dropping the destination (intersect).
    SourceIn,
    Darken,
    Lighten,
}

/// One textured quad: `transform` maps the unit square (0..1, y down) to target pixels.
#[derive(Clone, Copy, Debug)]
pub struct QuadDraw<'a> {
    pub texture: &'a Texture,
    /// Column-major 2×3 affine: `[a, b, c, d, e, f]` maps (u, v) to (a·u + c·v + e, b·u + d·v + f).
    pub transform: [f32; 6],
    /// Premultiplied RGBA multiplier.
    pub tint: [f32; 4],
    pub blend: BlendState,
}

/// Most stops a gradient can carry (extra stops are dropped).
pub const MAX_GRADIENT_STOPS: usize = 16;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum GradientShape {
    /// Along the line from `start` to `end`.
    Linear,
    /// Circles around `start`, reaching the last stop at `end`.
    Radial,
    /// Around `start`, starting at the direction of `end`.
    Sweep,
}

/// A gradient in the mesh's local coordinates. Stops are sorted positions (0..1) with
/// premultiplied colours.
#[derive(Clone, Debug, PartialEq)]
pub struct GradientPaint {
    pub shape: GradientShape,
    pub start: [f32; 2],
    pub end: [f32; 2],
    pub stops: Vec<(f32, [f32; 4])>,
}

/// How a mesh is coloured.
#[derive(Clone, Copy, Debug)]
pub enum MeshPaint<'a> {
    /// Premultiplied colour.
    Solid([f32; 4]),
    Gradient(&'a GradientPaint),
    /// A texture placed by `uv` (local → texture coordinates, `[a, b, c, d, e, f]` like
    /// [`QuadDraw::transform`]), with a premultiplied tint.
    Texture {
        texture: &'a Texture,
        uv: [f32; 6],
        tint: [f32; 4],
    },
}

const QUAD_VS: &str = r#"#version 300 es
layout(location = 0) in vec2 a_pos;
uniform mat3 u_xf;
uniform vec2 u_target;
uniform bool u_flip_v;
out vec2 v_uv;
void main() {
    vec3 p = u_xf * vec3(a_pos, 1.0);
    vec2 ndc = p.xy / u_target * 2.0 - 1.0;
    gl_Position = vec4(ndc.x, -ndc.y, 0.0, 1.0);
    v_uv = vec2(a_pos.x, u_flip_v ? 1.0 - a_pos.y : a_pos.y);
}
"#;

const MESH_VS: &str = r#"#version 300 es
layout(location = 0) in vec2 a_pos;
uniform mat3 u_xf;
uniform vec2 u_target;
out vec2 v_local;
void main() {
    vec3 p = u_xf * vec3(a_pos, 1.0);
    vec2 ndc = p.xy / u_target * 2.0 - 1.0;
    gl_Position = vec4(ndc.x, -ndc.y, 0.0, 1.0);
    v_local = a_pos;
}
"#;

/// Gradient over the mesh's local coordinates. Stops are premultiplied, so transparent stops
/// fade without dark fringes; a tiny ordered dither hides 8-bit banding (deterministic per pixel).
const MESH_GRADIENT_FS: &str = r#"#version 300 es
precision highp float;
#define MAX_STOPS 16
uniform int u_kind;
uniform vec2 u_start;
uniform vec2 u_end;
uniform int u_count;
uniform float u_at[MAX_STOPS];
uniform vec4 u_col[MAX_STOPS];
in vec2 v_local;
out vec4 o_color;
const float TAU = 6.28318530718;
void main() {
    vec2 d = u_end - u_start;
    vec2 p = v_local - u_start;
    float t;
    if (u_kind == 0) {
        t = dot(p, d) / max(dot(d, d), 1e-12);
    } else if (u_kind == 1) {
        t = length(p) / max(length(d), 1e-6);
    } else {
        float a = atan(p.y, p.x) - atan(d.y, d.x);
        t = fract(a / TAU + 1.0);
    }
    t = clamp(t, 0.0, 1.0);
    vec4 c = u_col[0];
    for (int i = 1; i < MAX_STOPS; i++) {
        if (i >= u_count) break;
        float a0 = u_at[i - 1];
        float a1 = u_at[i];
        if (t >= a1) {
            c = u_col[i];
        } else if (t > a0) {
            c = mix(u_col[i - 1], u_col[i], (t - a0) / max(a1 - a0, 1e-6));
            break;
        } else {
            break;
        }
    }
    float n = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
    c.rgb += (n - 0.5) / 255.0 * c.a;
    o_color = c;
}
"#;

/// A texture mapped over the mesh: `u_uv` takes local coordinates to texture coordinates, and
/// anything outside the texture is transparent (letterboxed media inside a shape).
const MESH_TEXTURE_FS: &str = r#"#version 300 es
precision highp float;
uniform sampler2D u_tex;
uniform mat3 u_uv;
uniform bool u_flip_v;
uniform bool u_premultiply;
uniform vec4 u_tint;
in vec2 v_local;
out vec4 o_color;
void main() {
    vec2 uv = (u_uv * vec3(v_local, 1.0)).xy;
    if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { o_color = vec4(0.0); return; }
    if (u_flip_v) uv.y = 1.0 - uv.y;
    vec4 c = texture(u_tex, uv);
    if (u_premultiply) c.rgb *= c.a;
    o_color = c * u_tint;
}
"#;

const MESH_TEXTURE_EXTERNAL_FS: &str = r#"#version 300 es
#extension GL_OES_EGL_image_external_essl3 : require
precision highp float;
uniform samplerExternalOES u_tex;
uniform mat3 u_uv;
uniform bool u_flip_v;
uniform bool u_premultiply;
uniform vec4 u_tint;
in vec2 v_local;
out vec4 o_color;
void main() {
    vec2 uv = (u_uv * vec3(v_local, 1.0)).xy;
    if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) { o_color = vec4(0.0); return; }
    if (u_flip_v) uv.y = 1.0 - uv.y;
    vec4 c = texture(u_tex, uv);
    if (u_premultiply) c.rgb *= c.a;
    o_color = c * u_tint;
}
"#;

const MESH_FS: &str = r#"#version 300 es
precision highp float;
uniform vec4 u_color;
in vec2 v_local;
out vec4 o_color;
void main() {
    o_color = u_color;
}
"#;

const QUAD_EXTERNAL_FS: &str = r#"#version 300 es
#extension GL_OES_EGL_image_external_essl3 : require
precision highp float;
uniform samplerExternalOES u_tex;
uniform bool u_premultiply;
uniform vec4 u_tint;
in vec2 v_uv;
out vec4 o_color;
void main() {
    vec4 c = texture(u_tex, v_uv);
    if (u_premultiply) c.rgb *= c.a;
    o_color = c * u_tint;
}
"#;

const QUAD_FS: &str = r#"#version 300 es
precision highp float;
uniform sampler2D u_tex;
uniform bool u_premultiply;
uniform vec4 u_tint;
in vec2 v_uv;
out vec4 o_color;
void main() {
    vec4 c = texture(u_tex, v_uv);
    if (u_premultiply) c.rgb *= c.a;
    o_color = c * u_tint;
}
"#;

pub(crate) const TEXTURE_EXTERNAL_OES: u32 = 0x8D65;

pub struct Gpu {
    gl: glow::Context,
    caps: Caps,
    programs: Vec<Program>,
    program_keys: HashMap<String, ProgramId>,
    /// Programs that failed to compile or link, with the error.
    failed_programs: HashMap<String, String>,
    quad_vao: glow::VertexArray,
    quad_program: ProgramId,
    quad_external_program: Option<ProgramId>,
    mesh_program: ProgramId,
    mesh_gradient_program: ProgramId,
    mesh_texture_program: ProgramId,
    mesh_texture_external_program: Option<ProgramId>,
    mesh_vao: glow::VertexArray,
    mesh_vbo: glow::Buffer,
    mesh_ibo: glow::Buffer,
    white: Texture,
    target_size: (u32, u32),
    /// Released render targets kept for reuse, with the frame they were last released in.
    pool: Vec<(RenderTarget, u64)>,
    msaa_pool: Vec<(crate::MsaaTarget, u64)>,
    frame: u64,
}

impl Gpu {
    /// Wraps the current GL context. `load` resolves GL function names (e.g. `EglContext::get_proc_address`).
    ///
    /// # Safety
    /// A GLES 3 context must be current on this thread, and must stay current while `Gpu` is used.
    pub unsafe fn new(mut load: impl FnMut(&str) -> *const c_void) -> Result<Self, GpuError> {
        let gl = glow::Context::from_loader_function(|name| load(name));
        let caps = probe(&gl);
        let quad_vao = gl.create_vertex_array().map_err(GpuError::Gl)?;
        gl.bind_vertex_array(Some(quad_vao));
        let vbo = gl.create_buffer().map_err(GpuError::Gl)?;
        gl.bind_buffer(glow::ARRAY_BUFFER, Some(vbo));
        let verts: [f32; 8] = [0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0, 1.0];
        let bytes: Vec<u8> = verts.iter().flat_map(|v| v.to_ne_bytes()).collect();
        gl.buffer_data_u8_slice(glow::ARRAY_BUFFER, &bytes, glow::STATIC_DRAW);
        gl.enable_vertex_attrib_array(0);
        gl.vertex_attrib_pointer_f32(0, 2, glow::FLOAT, false, 8, 0);
        let white_raw = new_texture(&gl, 1, 1, Format::Rgba8, Some(&[255, 255, 255, 255]))
            .map_err(GpuError::Gl)?;
        let mesh_vao = gl.create_vertex_array().map_err(GpuError::Gl)?;
        gl.bind_vertex_array(Some(mesh_vao));
        let mesh_vbo = gl.create_buffer().map_err(GpuError::Gl)?;
        let mesh_ibo = gl.create_buffer().map_err(GpuError::Gl)?;
        gl.bind_buffer(glow::ARRAY_BUFFER, Some(mesh_vbo));
        gl.bind_buffer(glow::ELEMENT_ARRAY_BUFFER, Some(mesh_ibo));
        gl.enable_vertex_attrib_array(0);
        gl.vertex_attrib_pointer_f32(0, 2, glow::FLOAT, false, 8, 0);
        gl.bind_vertex_array(None);
        let white = Texture {
            raw: white_raw,
            width: 1,
            height: 1,
            format: Format::Rgba8,
            flipped: false,
            premultiplied: true,
            external: false,
        };
        gl.pixel_store_i32(glow::UNPACK_ALIGNMENT, 1);
        gl.pixel_store_i32(glow::PACK_ALIGNMENT, 1);
        let mut gpu = Gpu {
            gl,
            caps,
            programs: Vec::new(),
            program_keys: HashMap::new(),
            failed_programs: HashMap::new(),
            quad_vao,
            quad_program: ProgramId(0),
            quad_external_program: None,
            mesh_program: ProgramId(0),
            mesh_gradient_program: ProgramId(0),
            mesh_texture_program: ProgramId(0),
            mesh_texture_external_program: None,
            mesh_vao,
            mesh_vbo,
            mesh_ibo,
            white,
            target_size: (1, 1),
            pool: Vec::new(),
            msaa_pool: Vec::new(),
            frame: 0,
        };
        gpu.quad_program = gpu.program("mz.quad", QUAD_VS, QUAD_FS)?;
        gpu.mesh_program = gpu.program("mz.mesh", MESH_VS, MESH_FS)?;
        gpu.mesh_gradient_program = gpu.program("mz.mesh.gradient", MESH_VS, MESH_GRADIENT_FS)?;
        gpu.mesh_texture_program = gpu.program("mz.mesh.texture", MESH_VS, MESH_TEXTURE_FS)?;
        if gpu.caps.external_images {
            gpu.quad_external_program = gpu
                .program("mz.quad.external", QUAD_VS, QUAD_EXTERNAL_FS)
                .ok();
            gpu.mesh_texture_external_program = gpu
                .program(
                    "mz.mesh.texture.external",
                    MESH_VS,
                    MESH_TEXTURE_EXTERNAL_FS,
                )
                .ok();
        }
        Ok(gpu)
    }

    pub(crate) fn quad_vao_raw(&self) -> glow::VertexArray {
        self.quad_vao
    }

    pub(crate) fn gl_and_program(&mut self, pid: ProgramId) -> (&glow::Context, &mut Program) {
        (&self.gl, &mut self.programs[pid.0])
    }

    pub(crate) fn apply_blend_pub(&self, b: BlendState) {
        self.apply_blend(b);
    }

    /// Size of the bound target.
    pub fn target_size(&self) -> (u32, u32) {
        self.target_size
    }

    /// A render target from the pool (contents undefined), or a new one.
    pub fn acquire_target(
        &mut self,
        w: u32,
        h: u32,
        format: Format,
    ) -> Result<RenderTarget, GpuError> {
        if let Some(i) = self
            .pool
            .iter()
            .position(|(t, _)| t.width() == w && t.height() == h && t.texture.format == format)
        {
            return Ok(self.pool.swap_remove(i).0);
        }
        self.create_target(w, h, format)
    }

    /// Returns a target to the pool for reuse.
    pub fn release_target(&mut self, t: RenderTarget) {
        self.pool.push((t, self.frame));
    }

    /// A multisampled target from the pool, or a new one.
    pub fn acquire_msaa_target(
        &mut self,
        w: u32,
        h: u32,
        samples: u32,
    ) -> Result<crate::MsaaTarget, GpuError> {
        let want = samples.min(self.caps.max_samples);
        if let Some(i) = self
            .msaa_pool
            .iter()
            .position(|(t, _)| t.width == w && t.height == h && t.samples == want)
        {
            return Ok(self.msaa_pool.swap_remove(i).0);
        }
        self.create_msaa_target(w, h, samples, Format::Rgba8)
    }

    pub fn release_msaa_target(&mut self, t: crate::MsaaTarget) {
        self.msaa_pool.push((t, self.frame));
    }

    /// Ends a frame: pooled targets unused for two frames are freed.
    pub fn end_frame(&mut self) {
        self.frame += 1;
        let keep_after = self.frame.saturating_sub(2);
        let (keep, drop): (Vec<_>, Vec<_>) =
            self.pool.drain(..).partition(|(_, f)| *f >= keep_after);
        self.pool = keep;
        for (t, _) in drop {
            self.delete_target(t);
        }
        let (keep, drop): (Vec<_>, Vec<_>) = self
            .msaa_pool
            .drain(..)
            .partition(|(_, f)| *f >= keep_after);
        self.msaa_pool = keep;
        for (t, _) in drop {
            self.delete_msaa_target(t);
        }
    }

    pub fn caps(&self) -> &Caps {
        &self.caps
    }

    /// Direct access for code that needs raw GL (effects, video import).
    pub fn gl(&self) -> &glow::Context {
        &self.gl
    }

    /// Compiles and links once per `key`; later calls return the cached program.
    pub fn program(&mut self, key: &str, vs: &str, fs: &str) -> Result<ProgramId, GpuError> {
        if let Some(id) = self.program_keys.get(key) {
            return Ok(*id);
        }
        // A shader this driver rejects is rejected every time: don't compile it every frame.
        if let Some(e) = self.failed_programs.get(key) {
            return Err(GpuError::Gl(e.clone()));
        }
        let raw = unsafe { compile(&self.gl, vs, fs) }.map_err(|e| {
            let e = format!("{key}: {e}");
            self.failed_programs.insert(key.to_owned(), e.clone());
            GpuError::Gl(e)
        })?;
        let id = ProgramId(self.programs.len());
        self.programs.push(Program {
            raw,
            uniforms: HashMap::new(),
        });
        self.program_keys.insert(key.to_owned(), id);
        Ok(id)
    }

    /// The best intermediate format: half float when the GPU can render to it.
    pub fn working_format(&self) -> Format {
        if self.caps.half_float_targets {
            Format::Rgba16F
        } else {
            Format::Rgba8
        }
    }

    /// Uploads top-down RGBA8 pixels.
    pub fn upload_rgba8(
        &mut self,
        w: u32,
        h: u32,
        pixels: &[u8],
        premultiplied: bool,
    ) -> Result<Texture, GpuError> {
        if pixels.len() != w as usize * h as usize * 4 {
            return Err(GpuError::Gl(format!(
                "upload: {} bytes for {w}×{h}",
                pixels.len()
            )));
        }
        self.check_size(w, h)?;
        let raw = unsafe { new_texture(&self.gl, w, h, Format::Rgba8, Some(pixels)) }
            .map_err(GpuError::Gl)?;
        Ok(Texture {
            raw,
            width: w,
            height: h,
            format: Format::Rgba8,
            flipped: false,
            premultiplied,
            external: false,
        })
    }

    /// Replaces the contents of an RGBA8 texture created by [`upload_rgba8`](Self::upload_rgba8).
    pub fn update_rgba8(&mut self, tex: &Texture, pixels: &[u8]) -> Result<(), GpuError> {
        if tex.external
            || tex.format != Format::Rgba8
            || pixels.len() != tex.width as usize * tex.height as usize * 4
        {
            return Err(GpuError::Gl("update_rgba8: size or format mismatch".into()));
        }
        unsafe {
            self.gl.bind_texture(glow::TEXTURE_2D, Some(tex.raw));
            self.gl.tex_sub_image_2d(
                glow::TEXTURE_2D,
                0,
                0,
                0,
                tex.width as i32,
                tex.height as i32,
                glow::RGBA,
                glow::UNSIGNED_BYTE,
                glow::PixelUnpackData::Slice(Some(pixels)),
            );
        }
        Ok(())
    }

    pub fn create_target(
        &mut self,
        w: u32,
        h: u32,
        format: Format,
    ) -> Result<RenderTarget, GpuError> {
        self.check_size(w, h)?;
        if format == Format::Rgba16F && !self.caps.half_float_targets {
            return Err(GpuError::Unsupported("half-float render targets".into()));
        }
        unsafe {
            let raw = new_texture(&self.gl, w, h, format, None).map_err(GpuError::Gl)?;
            let fbo = self.gl.create_framebuffer().map_err(GpuError::Gl)?;
            self.gl.bind_framebuffer(glow::FRAMEBUFFER, Some(fbo));
            self.gl.framebuffer_texture_2d(
                glow::FRAMEBUFFER,
                glow::COLOR_ATTACHMENT0,
                glow::TEXTURE_2D,
                Some(raw),
                0,
            );
            let status = self.gl.check_framebuffer_status(glow::FRAMEBUFFER);
            if status != glow::FRAMEBUFFER_COMPLETE {
                self.gl.delete_framebuffer(fbo);
                self.gl.delete_texture(raw);
                return Err(GpuError::Gl(format!(
                    "framebuffer incomplete: 0x{status:x}"
                )));
            }
            Ok(RenderTarget {
                texture: Texture {
                    raw,
                    width: w,
                    height: h,
                    format,
                    flipped: true,
                    premultiplied: true,
                    external: false,
                },
                fbo,
            })
        }
    }

    fn check_size(&self, w: u32, h: u32) -> Result<(), GpuError> {
        let max = self.caps.max_texture_size;
        if w == 0 || h == 0 || w > max || h > max {
            return Err(GpuError::Unsupported(format!(
                "texture {w}×{h} (max {max})"
            )));
        }
        Ok(())
    }

    pub fn delete_texture(&mut self, t: Texture) {
        unsafe { self.gl.delete_texture(t.raw) };
    }

    pub fn delete_target(&mut self, t: RenderTarget) {
        unsafe {
            self.gl.delete_framebuffer(t.fbo);
            self.gl.delete_texture(t.texture.raw);
        }
    }

    /// Directs drawing at `target`, or at the context's window surface of size `window` when `None`.
    pub fn bind_target(&mut self, target: Option<&RenderTarget>, window: (u32, u32)) {
        let (fbo, size) = match target {
            Some(t) => (Some(t.fbo), (t.width(), t.height())),
            None => (None, window),
        };
        unsafe {
            self.gl.bind_framebuffer(glow::FRAMEBUFFER, fbo);
            self.gl.viewport(0, 0, size.0 as i32, size.1 as i32);
        }
        self.target_size = size;
    }

    pub(crate) fn set_target_size(&mut self, size: (u32, u32)) {
        self.target_size = size;
    }

    /// Clears the bound target to a premultiplied colour.
    pub fn clear(&mut self, rgba: [f32; 4]) {
        unsafe {
            self.gl.disable(glow::SCISSOR_TEST);
            self.gl.clear_color(rgba[0], rgba[1], rgba[2], rgba[3]);
            self.gl.clear(glow::COLOR_BUFFER_BIT);
        }
    }

    fn apply_blend(&self, b: BlendState) {
        let gl = &self.gl;
        unsafe {
            if b == BlendState::Replace {
                gl.disable(glow::BLEND);
                return;
            }
            gl.enable(glow::BLEND);
            let eq = match b {
                BlendState::Darken => glow::MIN,
                BlendState::Lighten => glow::MAX,
                _ => glow::FUNC_ADD,
            };
            gl.blend_equation(eq);
            let (s, d) = match b {
                BlendState::Over => (glow::ONE, glow::ONE_MINUS_SRC_ALPHA),
                BlendState::Add => (glow::ONE, glow::ONE),
                BlendState::Multiply => (glow::DST_COLOR, glow::ONE_MINUS_SRC_ALPHA),
                BlendState::Screen => (glow::ONE, glow::ONE_MINUS_SRC_COLOR),
                BlendState::DestinationIn => (glow::ZERO, glow::SRC_ALPHA),
                BlendState::DestinationOut => (glow::ZERO, glow::ONE_MINUS_SRC_ALPHA),
                BlendState::SourceIn => (glow::DST_ALPHA, glow::ZERO),
                BlendState::Darken | BlendState::Lighten | BlendState::Replace => {
                    (glow::ONE, glow::ONE)
                }
            };
            gl.blend_func(s, d);
        }
    }

    /// Draws one textured quad into the bound target.
    pub fn draw_quad(&mut self, q: QuadDraw<'_>) {
        let (tw, th) = self.target_size;
        let pid = if q.texture.external {
            match self.quad_external_program {
                Some(p) => p,
                None => return,
            }
        } else {
            self.quad_program
        };
        let tex_target = if q.texture.external {
            TEXTURE_EXTERNAL_OES
        } else {
            glow::TEXTURE_2D
        };
        let prog = &mut self.programs[pid.0];
        unsafe {
            let gl = &self.gl;
            gl.use_program(Some(prog.raw));
            let t = q.transform;
            let m = [t[0], t[1], 0.0, t[2], t[3], 0.0, t[4], t[5], 1.0];
            gl.uniform_matrix_3_f32_slice(prog.uniform(gl, "u_xf").as_ref(), false, &m);
            gl.uniform_2_f32(prog.uniform(gl, "u_target").as_ref(), tw as f32, th as f32);
            gl.uniform_1_i32(
                prog.uniform(gl, "u_flip_v").as_ref(),
                q.texture.flipped as i32,
            );
            gl.uniform_1_i32(
                prog.uniform(gl, "u_premultiply").as_ref(),
                (!q.texture.premultiplied) as i32,
            );
            gl.uniform_4_f32_slice(prog.uniform(gl, "u_tint").as_ref(), &q.tint);
            gl.uniform_1_i32(prog.uniform(gl, "u_tex").as_ref(), 0);
            gl.active_texture(glow::TEXTURE0);
            gl.bind_texture(tex_target, Some(q.texture.raw));
        }
        self.apply_blend(q.blend);
        unsafe {
            self.gl.bind_vertex_array(Some(self.quad_vao));
            self.gl.draw_arrays(glow::TRIANGLE_STRIP, 0, 4);
        }
    }

    /// Draws indexed triangles (`positions` as x, y pairs in local units) with a premultiplied colour.
    pub fn draw_mesh(
        &mut self,
        positions: &[f32],
        indices: &[u32],
        transform: [f32; 6],
        rgba: [f32; 4],
        blend: BlendState,
    ) {
        self.draw_mesh_paint(positions, indices, transform, MeshPaint::Solid(rgba), blend);
    }

    /// Draws indexed triangles (`positions` as x, y pairs in local units) with any paint.
    pub fn draw_mesh_paint(
        &mut self,
        positions: &[f32],
        indices: &[u32],
        transform: [f32; 6],
        paint: MeshPaint<'_>,
        blend: BlendState,
    ) {
        if indices.is_empty() {
            return;
        }
        let (tw, th) = self.target_size;
        let pid = match paint {
            MeshPaint::Solid(_) => self.mesh_program,
            MeshPaint::Gradient(g) if g.stops.is_empty() => return,
            MeshPaint::Gradient(_) => self.mesh_gradient_program,
            MeshPaint::Texture { texture, .. } if texture.external => {
                match self.mesh_texture_external_program {
                    Some(p) => p,
                    None => return,
                }
            }
            MeshPaint::Texture { .. } => self.mesh_texture_program,
        };
        let prog = &mut self.programs[pid.0];
        unsafe {
            let gl = &self.gl;
            gl.use_program(Some(prog.raw));
            let t = transform;
            let m = [t[0], t[1], 0.0, t[2], t[3], 0.0, t[4], t[5], 1.0];
            gl.uniform_matrix_3_f32_slice(prog.uniform(gl, "u_xf").as_ref(), false, &m);
            gl.uniform_2_f32(prog.uniform(gl, "u_target").as_ref(), tw as f32, th as f32);
            match paint {
                MeshPaint::Solid(rgba) => {
                    gl.uniform_4_f32_slice(prog.uniform(gl, "u_color").as_ref(), &rgba);
                }
                MeshPaint::Gradient(g) => {
                    let n = g.stops.len().min(MAX_GRADIENT_STOPS);
                    let kind = match g.shape {
                        GradientShape::Linear => 0,
                        GradientShape::Radial => 1,
                        GradientShape::Sweep => 2,
                    };
                    gl.uniform_1_i32(prog.uniform(gl, "u_kind").as_ref(), kind);
                    gl.uniform_2_f32_slice(prog.uniform(gl, "u_start").as_ref(), &g.start);
                    gl.uniform_2_f32_slice(prog.uniform(gl, "u_end").as_ref(), &g.end);
                    gl.uniform_1_i32(prog.uniform(gl, "u_count").as_ref(), n as i32);
                    let at: Vec<f32> = g.stops[..n].iter().map(|s| s.0).collect();
                    let col: Vec<f32> = g.stops[..n].iter().flat_map(|s| s.1).collect();
                    gl.uniform_1_f32_slice(prog.uniform(gl, "u_at[0]").as_ref(), &at);
                    gl.uniform_4_f32_slice(prog.uniform(gl, "u_col[0]").as_ref(), &col);
                }
                MeshPaint::Texture { texture, uv, tint } => {
                    let u = [uv[0], uv[1], 0.0, uv[2], uv[3], 0.0, uv[4], uv[5], 1.0];
                    gl.uniform_matrix_3_f32_slice(prog.uniform(gl, "u_uv").as_ref(), false, &u);
                    gl.uniform_1_i32(
                        prog.uniform(gl, "u_flip_v").as_ref(),
                        texture.flipped as i32,
                    );
                    gl.uniform_1_i32(
                        prog.uniform(gl, "u_premultiply").as_ref(),
                        (!texture.premultiplied) as i32,
                    );
                    gl.uniform_4_f32_slice(prog.uniform(gl, "u_tint").as_ref(), &tint);
                    gl.uniform_1_i32(prog.uniform(gl, "u_tex").as_ref(), 0);
                    gl.active_texture(glow::TEXTURE0);
                    let target = if texture.external {
                        TEXTURE_EXTERNAL_OES
                    } else {
                        glow::TEXTURE_2D
                    };
                    gl.bind_texture(target, Some(texture.raw));
                }
            }
            gl.bind_vertex_array(Some(self.mesh_vao));
            gl.bind_buffer(glow::ARRAY_BUFFER, Some(self.mesh_vbo));
            gl.buffer_data_u8_slice(glow::ARRAY_BUFFER, as_bytes(positions), glow::STREAM_DRAW);
            gl.bind_buffer(glow::ELEMENT_ARRAY_BUFFER, Some(self.mesh_ibo));
            gl.buffer_data_u8_slice(
                glow::ELEMENT_ARRAY_BUFFER,
                as_bytes(indices),
                glow::STREAM_DRAW,
            );
        }
        self.apply_blend(blend);
        unsafe {
            self.gl
                .draw_elements(glow::TRIANGLES, indices.len() as i32, glow::UNSIGNED_INT, 0);
            self.gl.bind_vertex_array(None);
        }
    }

    /// Fills a quad with a premultiplied colour.
    pub fn fill_quad(&mut self, transform: [f32; 6], rgba: [f32; 4], blend: BlendState) {
        let white = Texture {
            raw: self.white.raw,
            width: 1,
            height: 1,
            format: Format::Rgba8,
            flipped: false,
            premultiplied: true,
            external: false,
        };
        self.draw_quad(QuadDraw {
            texture: &white,
            transform,
            tint: rgba,
            blend,
        });
    }

    /// Reads a target back as top-down RGBA8 (half-float targets are converted on the GPU first).
    pub fn read_rgba8(&mut self, target: &RenderTarget) -> Result<Vec<u8>, GpuError> {
        let (w, h) = (target.width(), target.height());
        if target.texture.format != Format::Rgba8 {
            let tmp = self.create_target(w, h, Format::Rgba8)?;
            let prev = self.target_size;
            self.bind_target(Some(&tmp), prev);
            self.clear([0.0; 4]);
            self.draw_quad(QuadDraw {
                texture: &target.texture,
                transform: [w as f32, 0.0, 0.0, h as f32, 0.0, 0.0],
                tint: [1.0; 4],
                blend: BlendState::Replace,
            });
            let out = self.read_rgba8(&tmp);
            self.delete_target(tmp);
            return out;
        }
        let mut buf = vec![0u8; w as usize * h as usize * 4];
        unsafe {
            self.gl
                .bind_framebuffer(glow::FRAMEBUFFER, Some(target.fbo));
            self.gl.read_pixels(
                0,
                0,
                w as i32,
                h as i32,
                glow::RGBA,
                glow::UNSIGNED_BYTE,
                glow::PixelPackData::Slice(Some(&mut buf)),
            );
        }
        // GL rows are bottom-up.
        let row = w as usize * 4;
        let mut flipped = vec![0u8; buf.len()];
        for y in 0..h as usize {
            flipped[y * row..(y + 1) * row]
                .copy_from_slice(&buf[(h as usize - 1 - y) * row..(h as usize - y) * row]);
        }
        self.check_error("read_rgba8")?;
        Ok(flipped)
    }

    /// Reads one pixel from the bound target at top-down coordinates (debug probes).
    pub fn read_pixel(&self, x: u32, y: u32) -> [u8; 4] {
        let (w, h) = self.target_size;
        let mut px = [0u8; 4];
        if w == 0 || h == 0 {
            return px;
        }
        let (x, y) = (x.min(w - 1), y.min(h - 1));
        unsafe {
            self.gl.read_pixels(
                x as i32,
                (h - 1 - y) as i32,
                1,
                1,
                glow::RGBA,
                glow::UNSIGNED_BYTE,
                glow::PixelPackData::Slice(Some(&mut px)),
            );
        }
        px
    }

    pub fn check_error(&self, what: &str) -> Result<(), GpuError> {
        let e = unsafe { self.gl.get_error() };
        if e == glow::NO_ERROR {
            Ok(())
        } else {
            Err(GpuError::Gl(format!("{what}: error 0x{e:x}")))
        }
    }

    pub fn finish(&self) {
        unsafe { self.gl.finish() };
    }
}

fn as_bytes<T: Copy>(v: &[T]) -> &[u8] {
    // SAFETY: f32 and u32 are plain data with no padding.
    unsafe { std::slice::from_raw_parts(v.as_ptr() as *const u8, std::mem::size_of_val(v)) }
}

unsafe fn probe(gl: &glow::Context) -> Caps {
    let s = |p| gl.get_parameter_string(p);
    let extensions: Vec<String> = gl.supported_extensions().iter().cloned().collect();
    let has = |e: &str| extensions.iter().any(|x| x == e);
    let version = s(glow::VERSION);
    let es32 = version.contains("OpenGL ES 3.2");
    let precision = gl.get_shader_precision_format(glow::FRAGMENT_SHADER, glow::HIGH_FLOAT);
    Caps {
        vendor: s(glow::VENDOR),
        renderer: s(glow::RENDERER),
        version,
        max_texture_size: gl.get_parameter_i32(glow::MAX_TEXTURE_SIZE).max(0) as u32,
        max_renderbuffer_size: gl.get_parameter_i32(glow::MAX_RENDERBUFFER_SIZE).max(0) as u32,
        max_samples: gl.get_parameter_i32(glow::MAX_SAMPLES).max(0) as u32,
        half_float_targets: es32
            || has("GL_EXT_color_buffer_half_float")
            || has("GL_EXT_color_buffer_float"),
        fragment_highp: precision.is_some_and(|p| p.precision > 0),
        external_images: has("GL_OES_EGL_image_external_essl3"),
        framebuffer_fetch: has("GL_EXT_shader_framebuffer_fetch")
            || has("GL_ARM_shader_framebuffer_fetch"),
        extensions,
    }
}
