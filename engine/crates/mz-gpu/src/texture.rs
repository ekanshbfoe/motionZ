use glow::HasContext;

/// Pixel storage of a texture.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Format {
    /// 8 bits per channel, straight or premultiplied as noted on the texture.
    Rgba8,
    /// Half float per channel: no banding in gradients, blurs and glows (ADR-0003).
    Rgba16F,
}

impl Format {
    pub(crate) fn gl(self) -> (i32, u32, u32) {
        match self {
            Format::Rgba8 => (glow::RGBA8 as i32, glow::RGBA, glow::UNSIGNED_BYTE),
            Format::Rgba16F => (glow::RGBA16F as i32, glow::RGBA, glow::HALF_FLOAT),
        }
    }

    pub fn bytes_per_pixel(self) -> usize {
        match self {
            Format::Rgba8 => 4,
            Format::Rgba16F => 8,
        }
    }
}

/// A GPU texture handle (cheap to copy; the GPU object is shared). Dropping it does not free GPU memory; call [`Gpu::delete_texture`](crate::Gpu::delete_texture)
/// (textures are pooled and recycled by the renderer).
#[derive(Debug, Clone)]
pub struct Texture {
    pub(crate) raw: glow::Texture,
    pub width: u32,
    pub height: u32,
    pub format: Format,
    /// Rows are stored bottom-up (render targets); uploads are top-down.
    pub(crate) flipped: bool,
    /// Colour channels already multiplied by alpha.
    pub premultiplied: bool,
    /// Sampled through `samplerExternalOES` (decoder frames imported from hardware buffers).
    pub external: bool,
}

impl Texture {
    /// The raw GL texture name, for code that manages textures it created through [`Gpu`](crate::Gpu).
    pub fn raw(&self) -> glow::Texture {
        self.raw
    }

    pub fn byte_size(&self) -> usize {
        self.width as usize * self.height as usize * self.format.bytes_per_pixel()
    }
}

/// A texture plus the framebuffer that renders into it.
#[derive(Debug)]
pub struct RenderTarget {
    pub texture: Texture,
    pub(crate) fbo: glow::Framebuffer,
}

impl RenderTarget {
    pub fn width(&self) -> u32 {
        self.texture.width
    }

    pub fn height(&self) -> u32 {
        self.texture.height
    }
}

pub(crate) unsafe fn new_texture(
    gl: &glow::Context,
    w: u32,
    h: u32,
    format: Format,
    data: Option<&[u8]>,
) -> Result<glow::Texture, String> {
    let tex = gl.create_texture()?;
    gl.bind_texture(glow::TEXTURE_2D, Some(tex));
    let (internal, fmt, ty) = format.gl();
    gl.tex_image_2d(
        glow::TEXTURE_2D,
        0,
        internal,
        w as i32,
        h as i32,
        0,
        fmt,
        ty,
        glow::PixelUnpackData::Slice(data),
    );
    gl.tex_parameter_i32(
        glow::TEXTURE_2D,
        glow::TEXTURE_MIN_FILTER,
        glow::LINEAR as i32,
    );
    gl.tex_parameter_i32(
        glow::TEXTURE_2D,
        glow::TEXTURE_MAG_FILTER,
        glow::LINEAR as i32,
    );
    gl.tex_parameter_i32(
        glow::TEXTURE_2D,
        glow::TEXTURE_WRAP_S,
        glow::CLAMP_TO_EDGE as i32,
    );
    gl.tex_parameter_i32(
        glow::TEXTURE_2D,
        glow::TEXTURE_WRAP_T,
        glow::CLAMP_TO_EDGE as i32,
    );
    Ok(tex)
}
