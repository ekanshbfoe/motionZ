use std::collections::HashMap;

use glow::HasContext;

/// Handle to a linked program in the [`Gpu`](crate::Gpu) cache.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct ProgramId(pub(crate) usize);

pub(crate) struct Program {
    pub raw: glow::Program,
    pub uniforms: HashMap<String, Option<glow::UniformLocation>>,
}

impl Program {
    pub unsafe fn uniform(
        &mut self,
        gl: &glow::Context,
        name: &str,
    ) -> Option<glow::UniformLocation> {
        if let Some(u) = self.uniforms.get(name) {
            return *u;
        }
        let loc = gl.get_uniform_location(self.raw, name);
        self.uniforms.insert(name.to_owned(), loc);
        loc
    }
}

pub(crate) unsafe fn compile(
    gl: &glow::Context,
    vs: &str,
    fs: &str,
) -> Result<glow::Program, String> {
    let program = gl.create_program()?;
    let mut shaders = Vec::new();
    for (kind, src, label) in [
        (glow::VERTEX_SHADER, vs, "vertex"),
        (glow::FRAGMENT_SHADER, fs, "fragment"),
    ] {
        let s = gl.create_shader(kind)?;
        gl.shader_source(s, src);
        gl.compile_shader(s);
        if !gl.get_shader_compile_status(s) {
            let log = gl.get_shader_info_log(s);
            gl.delete_shader(s);
            gl.delete_program(program);
            return Err(format!("{label} shader: {log}"));
        }
        gl.attach_shader(program, s);
        shaders.push(s);
    }
    gl.bind_attrib_location(program, 0, "a_pos");
    gl.link_program(program);
    for s in shaders {
        gl.detach_shader(program, s);
        gl.delete_shader(s);
    }
    if !gl.get_program_link_status(program) {
        let log = gl.get_program_info_log(program);
        gl.delete_program(program);
        return Err(format!("link: {log}"));
    }
    Ok(program)
}
