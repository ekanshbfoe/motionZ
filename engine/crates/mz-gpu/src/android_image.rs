//! Zero-copy import of `AHardwareBuffer`s (decoder output) as external textures (ADR-0005).

use std::ffi::c_void;

use glow::HasContext;

use crate::egl::EglContext;
use crate::gpu::{Gpu, GpuError, TEXTURE_EXTERNAL_OES};
use crate::texture::{Format, Texture};

const EGL_NATIVE_BUFFER_ANDROID: u32 = 0x3140;
const EGL_IMAGE_PRESERVED_KHR: i32 = 0x30D2;
const EGL_NONE: i32 = 0x3038;
const EGL_TRUE: i32 = 1;

type GetNativeClientBuffer = unsafe extern "C" fn(*const c_void) -> *mut c_void;
type CreateImage =
    unsafe extern "C" fn(*mut c_void, *mut c_void, u32, *mut c_void, *const i32) -> *mut c_void;
type DestroyImage = unsafe extern "C" fn(*mut c_void, *mut c_void) -> u32;
type ImageTargetTexture = unsafe extern "C" fn(u32, *mut c_void);

/// Resolved extension entry points.
pub struct HardwareBufferImporter {
    get_client_buffer: GetNativeClientBuffer,
    create_image: CreateImage,
    destroy_image: DestroyImage,
    target_texture: ImageTargetTexture,
    display: *mut c_void,
}

/// A hardware buffer bound to a texture. Keep the source image alive until this is released.
pub struct ImportedFrame {
    pub texture: Texture,
    image: *mut c_void,
}

impl HardwareBufferImporter {
    pub fn new(ctx: &EglContext) -> Result<Self, GpuError> {
        let f = |n: &str| {
            let p = ctx.get_proc_address(n);
            if p.is_null() {
                Err(GpuError::Unsupported(n.to_owned()))
            } else {
                Ok(p)
            }
        };
        unsafe {
            Ok(HardwareBufferImporter {
                get_client_buffer: std::mem::transmute::<*const c_void, GetNativeClientBuffer>(f(
                    "eglGetNativeClientBufferANDROID",
                )?),
                create_image: std::mem::transmute::<*const c_void, CreateImage>(f(
                    "eglCreateImageKHR",
                )?),
                destroy_image: std::mem::transmute::<*const c_void, DestroyImage>(f(
                    "eglDestroyImageKHR",
                )?),
                target_texture: std::mem::transmute::<*const c_void, ImageTargetTexture>(f(
                    "glEGLImageTargetTexture2DOES",
                )?),
                display: ctx.raw_display(),
            })
        }
    }

    /// Wraps `buffer` (an `AHardwareBuffer*`) in an external texture of the given display size.
    ///
    /// # Safety
    /// `buffer` must be a valid hardware buffer that outlives the returned frame.
    pub unsafe fn import(
        &self,
        gpu: &Gpu,
        buffer: *const c_void,
        width: u32,
        height: u32,
    ) -> Result<ImportedFrame, GpuError> {
        let client = (self.get_client_buffer)(buffer);
        if client.is_null() {
            return Err(GpuError::Egl(
                "eglGetNativeClientBufferANDROID failed".into(),
            ));
        }
        let attrs = [EGL_IMAGE_PRESERVED_KHR, EGL_TRUE, EGL_NONE];
        let image = (self.create_image)(
            self.display,
            std::ptr::null_mut(),
            EGL_NATIVE_BUFFER_ANDROID,
            client,
            attrs.as_ptr(),
        );
        if image.is_null() {
            return Err(GpuError::Egl("eglCreateImageKHR failed".into()));
        }
        let gl = gpu.gl();
        let raw = gl.create_texture().map_err(GpuError::Gl)?;
        gl.bind_texture(TEXTURE_EXTERNAL_OES, Some(raw));
        gl.tex_parameter_i32(
            TEXTURE_EXTERNAL_OES,
            glow::TEXTURE_MIN_FILTER,
            glow::LINEAR as i32,
        );
        gl.tex_parameter_i32(
            TEXTURE_EXTERNAL_OES,
            glow::TEXTURE_MAG_FILTER,
            glow::LINEAR as i32,
        );
        gl.tex_parameter_i32(
            TEXTURE_EXTERNAL_OES,
            glow::TEXTURE_WRAP_S,
            glow::CLAMP_TO_EDGE as i32,
        );
        gl.tex_parameter_i32(
            TEXTURE_EXTERNAL_OES,
            glow::TEXTURE_WRAP_T,
            glow::CLAMP_TO_EDGE as i32,
        );
        (self.target_texture)(TEXTURE_EXTERNAL_OES, image);
        gpu.check_error("EGLImageTargetTexture2DOES")?;
        Ok(ImportedFrame {
            texture: Texture {
                raw,
                width,
                height,
                format: Format::Rgba8,
                flipped: false,
                premultiplied: true,
                external: true,
            },
            image,
        })
    }

    /// Frees only the EGL image, for when the GL context and its textures are going away
    /// anyway. EGL images belong to the display and would outlive the context.
    pub fn forget(&self, frame: ImportedFrame) {
        unsafe { (self.destroy_image)(self.display, frame.image) };
    }

    pub fn release(&self, gpu: &Gpu, frame: ImportedFrame) {
        unsafe {
            gpu.gl().delete_texture(frame.texture.raw);
            (self.destroy_image)(self.display, frame.image);
        }
    }
}
