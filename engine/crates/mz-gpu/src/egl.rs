use std::ffi::c_void;

use khronos_egl as egl;

use crate::gpu::GpuError;

type Egl = egl::DynamicInstance<egl::EGL1_4>;

const EGL_PLATFORM_SURFACELESS_MESA: egl::Enum = 0x31DD;
const EGL_OPENGL_ES3_BIT: egl::Int = 0x0040;
const EGL_CONTEXT_MAJOR_VERSION: egl::Int = 0x3098;
const EGL_CONTEXT_MINOR_VERSION: egl::Int = 0x30FB;
/// `EGL_RECORDABLE_ANDROID`: the config can feed a MediaCodec input surface.
const EGL_RECORDABLE_ANDROID: egl::Int = 0x3142;

/// Where the context draws by default.
pub enum Target {
    /// No default framebuffer; render into textures only.
    Headless,
    /// An `ANativeWindow*` (preview surface or encoder input surface).
    Window {
        window: *mut c_void,
        recordable: bool,
        /// RGBA 10:10:10:2 (an HEVC Main10 encoder's input surface).
        ten_bit: bool,
    },
}

/// An EGL display, context and (optional) surface. Not `Send`: use it on the thread that made it.
pub struct EglContext {
    egl: Egl,
    display: egl::Display,
    context: egl::Context,
    surface: Option<egl::Surface>,
    config: egl::Config,
}

impl EglContext {
    pub fn new(target: Target) -> Result<Self, GpuError> {
        let egl = unsafe { Egl::load_required() }
            .map_err(|e| GpuError::Egl(format!("load libEGL: {e}")))?;
        let display = Self::open_display(&egl)?;
        egl.initialize(display)
            .map_err(|e| GpuError::Egl(format!("initialize: {e}")))?;
        egl.bind_api(egl::OPENGL_ES_API)
            .map_err(|e| GpuError::Egl(format!("bind api: {e}")))?;

        let (surface_bit, recordable, ten_bit) = match &target {
            Target::Headless => (egl::PBUFFER_BIT, false, false),
            Target::Window {
                recordable,
                ten_bit,
                ..
            } => (egl::WINDOW_BIT, *recordable, *ten_bit),
        };
        let (rgb, alpha) = if ten_bit { (10, 2) } else { (8, 8) };
        let mut attrs = vec![
            egl::RED_SIZE,
            rgb,
            egl::GREEN_SIZE,
            rgb,
            egl::BLUE_SIZE,
            rgb,
            egl::ALPHA_SIZE,
            alpha,
            egl::RENDERABLE_TYPE,
            EGL_OPENGL_ES3_BIT,
            egl::SURFACE_TYPE,
            surface_bit,
        ];
        if recordable {
            attrs.extend([EGL_RECORDABLE_ANDROID, 1]);
        }
        attrs.push(egl::NONE);
        let config = egl
            .choose_first_config(display, &attrs)
            .map_err(|e| GpuError::Egl(format!("choose config: {e}")))?
            .ok_or_else(|| {
                GpuError::Egl(if ten_bit {
                    "no 10-bit GLES 3 config".into()
                } else {
                    "no GLES 3 config".into()
                })
            })?;
        let ctx_attrs = [
            EGL_CONTEXT_MAJOR_VERSION,
            3,
            EGL_CONTEXT_MINOR_VERSION,
            0,
            egl::NONE,
        ];
        let context = egl
            .create_context(display, config, None, &ctx_attrs)
            .map_err(|e| GpuError::Egl(format!("create context: {e}")))?;

        let surface = match target {
            Target::Window { window, .. } => Some(
                unsafe {
                    egl.create_window_surface(
                        display,
                        config,
                        window as egl::NativeWindowType,
                        None,
                    )
                }
                .map_err(|e| GpuError::Egl(format!("window surface: {e}")))?,
            ),
            Target::Headless => {
                let exts = egl
                    .query_string(Some(display), egl::EXTENSIONS)
                    .map(|s| s.to_string_lossy().into_owned())
                    .unwrap_or_default();
                if exts.contains("EGL_KHR_surfaceless_context") {
                    None
                } else {
                    Some(
                        egl.create_pbuffer_surface(
                            display,
                            config,
                            &[egl::WIDTH, 1, egl::HEIGHT, 1, egl::NONE],
                        )
                        .map_err(|e| GpuError::Egl(format!("pbuffer: {e}")))?,
                    )
                }
            }
        };
        let ctx = EglContext {
            egl,
            display,
            context,
            surface,
            config,
        };
        ctx.make_current()?;
        Ok(ctx)
    }

    fn open_display(egl: &Egl) -> Result<egl::Display, GpuError> {
        // Prefer Mesa's surfaceless platform on hosts with no display server; fall back to the default display (Android).
        if let Ok(e15) = unsafe { egl::DynamicInstance::<egl::EGL1_5>::load_required() } {
            let client_exts = e15
                .query_string(None, egl::EXTENSIONS)
                .map(|s| s.to_string_lossy().into_owned())
                .unwrap_or_default();
            if client_exts.contains("EGL_MESA_platform_surfaceless") {
                if let Ok(d) = unsafe {
                    e15.get_platform_display(
                        EGL_PLATFORM_SURFACELESS_MESA,
                        egl::DEFAULT_DISPLAY,
                        &[egl::ATTRIB_NONE],
                    )
                } {
                    return Ok(unsafe { egl::Display::from_ptr(d.as_ptr()) });
                }
            }
        }
        unsafe { egl.get_display(egl::DEFAULT_DISPLAY) }
            .ok_or_else(|| GpuError::Egl("no EGL display".into()))
    }

    pub fn make_current(&self) -> Result<(), GpuError> {
        self.egl
            .make_current(self.display, self.surface, self.surface, Some(self.context))
            .map_err(|e| GpuError::Egl(format!("make current: {e}")))
    }

    /// Presents the window surface (no-op when headless).
    pub fn swap(&self) -> Result<(), GpuError> {
        if let Some(s) = self.surface {
            self.egl
                .swap_buffers(self.display, s)
                .map_err(|e| GpuError::Egl(format!("swap: {e}")))?;
        }
        Ok(())
    }

    /// 1 = wait for vsync on swap (preview pacing), 0 = do not wait.
    pub fn set_swap_interval(&self, n: i32) -> bool {
        self.egl.swap_interval(self.display, n).is_ok()
    }

    /// Sets the presentation timestamp of the next swap (encoder input surfaces), via
    /// `eglPresentationTimeANDROID` when available.
    pub fn set_presentation_time_ns(&self, ns: i64) -> bool {
        type PresentationTime =
            unsafe extern "C" fn(egl::EGLDisplay, egl::EGLSurface, i64) -> egl::Boolean;
        let (Some(s), Some(f)) = (
            self.surface,
            self.egl.get_proc_address("eglPresentationTimeANDROID"),
        ) else {
            return false;
        };
        let f: PresentationTime = unsafe { std::mem::transmute(f) };
        unsafe { f(self.display.as_ptr(), s.as_ptr(), ns) == egl::TRUE }
    }

    /// Size of the window surface in pixels.
    pub fn surface_size(&self) -> Option<(i32, i32)> {
        let s = self.surface?;
        let w = self.egl.query_surface(self.display, s, egl::WIDTH).ok()?;
        let h = self.egl.query_surface(self.display, s, egl::HEIGHT).ok()?;
        Some((w, h))
    }

    /// Replaces the window surface (preview resize or a new Surface from Flutter).
    pub fn set_window(&mut self, window: *mut c_void) -> Result<(), GpuError> {
        if let Some(old) = self.surface.take() {
            let _ = self
                .egl
                .make_current(self.display, None, None, Some(self.context));
            let _ = self.egl.destroy_surface(self.display, old);
        }
        let s = unsafe {
            self.egl.create_window_surface(
                self.display,
                self.config,
                window as egl::NativeWindowType,
                None,
            )
        }
        .map_err(|e| GpuError::Egl(format!("window surface: {e}")))?;
        self.surface = Some(s);
        self.make_current()
    }

    /// The raw `EGLDisplay`, for extension calls.
    pub fn raw_display(&self) -> *mut c_void {
        self.display.as_ptr()
    }

    pub fn get_proc_address(&self, name: &str) -> *const c_void {
        self.egl
            .get_proc_address(name)
            .map(|f| f as *const c_void)
            .unwrap_or(std::ptr::null())
    }
}

impl Drop for EglContext {
    fn drop(&mut self) {
        let _ = self.egl.make_current(self.display, None, None, None);
        if let Some(s) = self.surface.take() {
            let _ = self.egl.destroy_surface(self.display, s);
        }
        let _ = self.egl.destroy_context(self.display, self.context);
    }
}
