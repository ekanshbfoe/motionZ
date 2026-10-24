//! Multisampled render targets: draw into a renderbuffer with N samples, then resolve into a
//! texture or the window. Vector edges and rotated images get antialiased for free.

use glow::HasContext;

use crate::gpu::{Gpu, GpuError};
use crate::texture::{Format, RenderTarget};

pub struct MsaaTarget {
    pub(crate) fbo: glow::Framebuffer,
    rbo: glow::Renderbuffer,
    pub width: u32,
    pub height: u32,
    pub samples: u32,
}

impl Gpu {
    /// A multisampled target (`samples` is clamped to what the GPU supports; 0 or 1 is refused).
    pub fn create_msaa_target(
        &mut self,
        w: u32,
        h: u32,
        samples: u32,
        format: Format,
    ) -> Result<MsaaTarget, GpuError> {
        let samples = samples.min(self.caps().max_samples);
        if samples < 2 {
            return Err(GpuError::Unsupported("multisampling".into()));
        }
        let (internal, _, _) = format.gl();
        let gl = self.gl();
        unsafe {
            let rbo = gl.create_renderbuffer().map_err(GpuError::Gl)?;
            gl.bind_renderbuffer(glow::RENDERBUFFER, Some(rbo));
            gl.renderbuffer_storage_multisample(
                glow::RENDERBUFFER,
                samples as i32,
                internal as u32,
                w as i32,
                h as i32,
            );
            let fbo = gl.create_framebuffer().map_err(GpuError::Gl)?;
            gl.bind_framebuffer(glow::FRAMEBUFFER, Some(fbo));
            gl.framebuffer_renderbuffer(
                glow::FRAMEBUFFER,
                glow::COLOR_ATTACHMENT0,
                glow::RENDERBUFFER,
                Some(rbo),
            );
            let status = gl.check_framebuffer_status(glow::FRAMEBUFFER);
            if status != glow::FRAMEBUFFER_COMPLETE {
                gl.delete_framebuffer(fbo);
                gl.delete_renderbuffer(rbo);
                return Err(GpuError::Gl(format!(
                    "msaa framebuffer incomplete: 0x{status:x}"
                )));
            }
            Ok(MsaaTarget {
                fbo,
                rbo,
                width: w,
                height: h,
                samples,
            })
        }
    }

    pub fn delete_msaa_target(&mut self, t: MsaaTarget) {
        unsafe {
            self.gl().delete_framebuffer(t.fbo);
            self.gl().delete_renderbuffer(t.rbo);
        }
    }

    /// Directs drawing at the multisampled target.
    pub fn bind_msaa(&mut self, t: &MsaaTarget) {
        unsafe {
            self.gl().bind_framebuffer(glow::FRAMEBUFFER, Some(t.fbo));
            self.gl().viewport(0, 0, t.width as i32, t.height as i32);
        }
        self.set_target_size((t.width, t.height));
    }

    /// Resolves the samples into `dst` (or the window when `None`); sizes must match.
    pub fn resolve(&mut self, src: &MsaaTarget, dst: Option<&RenderTarget>) {
        let gl = self.gl();
        unsafe {
            gl.bind_framebuffer(glow::READ_FRAMEBUFFER, Some(src.fbo));
            gl.bind_framebuffer(glow::DRAW_FRAMEBUFFER, dst.map(|d| d.fbo));
            let (w, h) = (src.width as i32, src.height as i32);
            gl.blit_framebuffer(
                0,
                0,
                w,
                h,
                0,
                0,
                w,
                h,
                glow::COLOR_BUFFER_BIT,
                glow::NEAREST,
            );
            gl.bind_framebuffer(glow::FRAMEBUFFER, dst.map(|d| d.fbo));
        }
    }
}
