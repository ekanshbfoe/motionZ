//! Thin owning wrappers over `AMediaExtractor`, `AMediaCodec` and `AMediaMuxer` that expose
//! buffer indices, so decoded buffers can be held across calls.

use std::ffi::CString;
use std::fs::File;
use std::os::fd::AsRawFd;
use std::path::Path;
use std::ptr::NonNull;
use std::time::Duration;

use ndk::media::media_format::MediaFormat;
use ndk::native_window::NativeWindow;
use ndk_sys as sys;

#[derive(Debug)]
pub struct MediaError(pub String);

impl std::fmt::Display for MediaError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for MediaError {}

pub type Result<T> = std::result::Result<T, MediaError>;

fn check(status: sys::media_status_t, what: &str) -> Result<()> {
    if status == sys::media_status_t::AMEDIA_OK {
        Ok(())
    } else {
        Err(MediaError(format!("{what} failed: status {}", status.0)))
    }
}

pub const BUFFER_FLAG_KEY_FRAME: u32 = 1;
pub const BUFFER_FLAG_CODEC_CONFIG: u32 = 2;
pub const BUFFER_FLAG_END_OF_STREAM: u32 = 4;
pub const SAMPLE_FLAG_SYNC: u32 = 1;

// ------------------------------------------------------------------ extractor

pub struct Extractor {
    raw: NonNull<sys::AMediaExtractor>,
    _file: File,
}

unsafe impl Send for Extractor {}

#[derive(Clone, Copy, Debug)]
pub enum Seek {
    PreviousSync,
    NextSync,
    ClosestSync,
}

impl Extractor {
    pub fn open(path: &Path) -> Result<Self> {
        let file =
            File::open(path).map_err(|e| MediaError(format!("open {}: {e}", path.display())))?;
        let len = file.metadata().map(|m| m.len()).unwrap_or(0) as i64;
        let raw = NonNull::new(unsafe { sys::AMediaExtractor_new() })
            .ok_or_else(|| MediaError("AMediaExtractor_new".into()))?;
        let ex = Extractor { raw, _file: file };
        check(
            unsafe {
                sys::AMediaExtractor_setDataSourceFd(raw.as_ptr(), ex._file.as_raw_fd(), 0, len)
            },
            "setDataSourceFd",
        )?;
        Ok(ex)
    }

    pub fn track_count(&self) -> usize {
        unsafe { sys::AMediaExtractor_getTrackCount(self.raw.as_ptr()) }
    }

    pub fn track_format(&self, i: usize) -> Option<MediaFormat> {
        NonNull::new(unsafe { sys::AMediaExtractor_getTrackFormat(self.raw.as_ptr(), i) })
            .map(|p| unsafe { MediaFormat::from_ptr(p) })
    }

    pub fn select(&self, i: usize) -> Result<()> {
        check(
            unsafe { sys::AMediaExtractor_selectTrack(self.raw.as_ptr(), i) },
            "selectTrack",
        )
    }

    pub fn seek(&self, us: i64, mode: Seek) -> Result<()> {
        let m = match mode {
            Seek::PreviousSync => sys::SeekMode::AMEDIAEXTRACTOR_SEEK_PREVIOUS_SYNC,
            Seek::NextSync => sys::SeekMode::AMEDIAEXTRACTOR_SEEK_NEXT_SYNC,
            Seek::ClosestSync => sys::SeekMode::AMEDIAEXTRACTOR_SEEK_CLOSEST_SYNC,
        };
        check(
            unsafe { sys::AMediaExtractor_seekTo(self.raw.as_ptr(), us, m) },
            "seekTo",
        )
    }

    /// Reads the current sample into `buf`; `None` at end of stream.
    pub fn read_sample(&self, buf: &mut [u8]) -> Option<usize> {
        let n = unsafe {
            sys::AMediaExtractor_readSampleData(self.raw.as_ptr(), buf.as_mut_ptr(), buf.len())
        };
        (n >= 0).then_some(n as usize)
    }

    pub fn sample_time(&self) -> i64 {
        unsafe { sys::AMediaExtractor_getSampleTime(self.raw.as_ptr()) }
    }

    pub fn sample_flags(&self) -> u32 {
        unsafe { sys::AMediaExtractor_getSampleFlags(self.raw.as_ptr()) }
    }

    pub fn sample_track(&self) -> i32 {
        unsafe { sys::AMediaExtractor_getSampleTrackIndex(self.raw.as_ptr()) }
    }

    pub fn advance(&self) -> bool {
        unsafe { sys::AMediaExtractor_advance(self.raw.as_ptr()) }
    }
}

impl Drop for Extractor {
    fn drop(&mut self) {
        unsafe { sys::AMediaExtractor_delete(self.raw.as_ptr()) };
    }
}

// ------------------------------------------------------------------ codec

pub struct Codec {
    raw: NonNull<sys::AMediaCodec>,
    started: bool,
}

unsafe impl Send for Codec {}

#[derive(Clone, Copy, Debug)]
pub struct OutInfo {
    pub index: usize,
    pub offset: i32,
    pub size: i32,
    pub pts_us: i64,
    pub flags: u32,
}

#[derive(Debug)]
pub enum Output {
    Buffer(OutInfo),
    TryAgain,
    FormatChanged,
    BuffersChanged,
}

impl Codec {
    pub fn decoder(mime: &str) -> Result<Self> {
        let m = CString::new(mime).unwrap();
        let raw = NonNull::new(unsafe { sys::AMediaCodec_createDecoderByType(m.as_ptr()) })
            .ok_or_else(|| MediaError(format!("no decoder for {mime}")))?;
        Ok(Codec {
            raw,
            started: false,
        })
    }

    /// A codec by its component name (e.g. `c2.android.avc.decoder`).
    pub fn by_name(name: &str) -> Result<Self> {
        let n = CString::new(name).unwrap();
        let raw = NonNull::new(unsafe { sys::AMediaCodec_createCodecByName(n.as_ptr()) })
            .ok_or_else(|| MediaError(format!("no codec named {name}")))?;
        Ok(Codec {
            raw,
            started: false,
        })
    }

    pub fn encoder(mime: &str) -> Result<Self> {
        let m = CString::new(mime).unwrap();
        let raw = NonNull::new(unsafe { sys::AMediaCodec_createEncoderByType(m.as_ptr()) })
            .ok_or_else(|| MediaError(format!("no encoder for {mime}")))?;
        Ok(Codec {
            raw,
            started: false,
        })
    }

    pub fn configure(
        &self,
        format: &MediaFormat,
        surface: Option<&NativeWindow>,
        encode: bool,
    ) -> Result<()> {
        let flags = if encode {
            sys::AMEDIACODEC_CONFIGURE_FLAG_ENCODE as u32
        } else {
            0
        };
        let win = surface.map_or(std::ptr::null_mut(), |s| s.ptr().as_ptr());
        check(
            unsafe {
                sys::AMediaCodec_configure(
                    self.raw.as_ptr(),
                    format.as_ptr(),
                    win,
                    std::ptr::null_mut(),
                    flags,
                )
            },
            "configure",
        )
    }

    pub fn create_input_surface(&self) -> Result<NativeWindow> {
        let mut out: *mut sys::ANativeWindow = std::ptr::null_mut();
        check(
            unsafe { sys::AMediaCodec_createInputSurface(self.raw.as_ptr(), &mut out) },
            "createInputSurface",
        )?;
        NonNull::new(out)
            .map(|p| unsafe { NativeWindow::from_ptr(p) })
            .ok_or_else(|| MediaError("null input surface".into()))
    }

    /// Asks a running encoder for a sync (IDR) frame soon (`MediaCodec.PARAMETER_KEY_REQUEST_SYNC_FRAME`).
    pub fn request_sync_frame(&self) -> Result<()> {
        let mut params = MediaFormat::new();
        params.set_i32("request-sync", 0);
        check(
            unsafe { sys::AMediaCodec_setParameters(self.raw.as_ptr(), params.as_ptr()) },
            "setParameters(request-sync)",
        )
    }

    pub fn start(&mut self) -> Result<()> {
        check(
            unsafe { sys::AMediaCodec_start(self.raw.as_ptr()) },
            "start",
        )?;
        self.started = true;
        Ok(())
    }

    pub fn flush(&self) -> Result<()> {
        check(
            unsafe { sys::AMediaCodec_flush(self.raw.as_ptr()) },
            "flush",
        )
    }

    pub fn dequeue_input(&self, timeout: Duration) -> Option<usize> {
        let r = unsafe {
            sys::AMediaCodec_dequeueInputBuffer(self.raw.as_ptr(), timeout.as_micros() as i64)
        };
        (r >= 0).then_some(r as usize)
    }

    pub fn input_buffer(&mut self, index: usize) -> &mut [u8] {
        let mut size = 0usize;
        let p = unsafe { sys::AMediaCodec_getInputBuffer(self.raw.as_ptr(), index, &mut size) };
        if p.is_null() {
            &mut []
        } else {
            unsafe { std::slice::from_raw_parts_mut(p, size) }
        }
    }

    pub fn queue_input(&self, index: usize, size: usize, pts_us: i64, flags: u32) -> Result<()> {
        check(
            unsafe {
                sys::AMediaCodec_queueInputBuffer(
                    self.raw.as_ptr(),
                    index,
                    0,
                    size,
                    pts_us as u64,
                    flags,
                )
            },
            "queueInputBuffer",
        )
    }

    pub fn dequeue_output(&self, timeout: Duration) -> Result<Output> {
        let mut info = sys::AMediaCodecBufferInfo {
            offset: 0,
            size: 0,
            presentationTimeUs: 0,
            flags: 0,
        };
        let r = unsafe {
            sys::AMediaCodec_dequeueOutputBuffer(
                self.raw.as_ptr(),
                &mut info,
                timeout.as_micros() as i64,
            )
        };
        Ok(if r >= 0 {
            Output::Buffer(OutInfo {
                index: r as usize,
                offset: info.offset,
                size: info.size,
                pts_us: info.presentationTimeUs,
                flags: info.flags,
            })
        } else if r == sys::AMEDIACODEC_INFO_TRY_AGAIN_LATER as isize {
            Output::TryAgain
        } else if r == sys::AMEDIACODEC_INFO_OUTPUT_FORMAT_CHANGED as isize {
            Output::FormatChanged
        } else if r == sys::AMEDIACODEC_INFO_OUTPUT_BUFFERS_CHANGED as isize {
            Output::BuffersChanged
        } else {
            return Err(MediaError(format!("dequeueOutputBuffer: {r}")));
        })
    }

    pub fn output_buffer(&self, info: &OutInfo) -> &[u8] {
        let mut size = 0usize;
        let p =
            unsafe { sys::AMediaCodec_getOutputBuffer(self.raw.as_ptr(), info.index, &mut size) };
        if p.is_null() || info.size <= 0 {
            &[]
        } else {
            unsafe { std::slice::from_raw_parts(p.add(info.offset as usize), info.size as usize) }
        }
    }

    pub fn release_output(&self, index: usize, render: bool) {
        unsafe { sys::AMediaCodec_releaseOutputBuffer(self.raw.as_ptr(), index, render) };
    }

    pub fn output_format(&self) -> Option<MediaFormat> {
        NonNull::new(unsafe { sys::AMediaCodec_getOutputFormat(self.raw.as_ptr()) })
            .map(|p| unsafe { MediaFormat::from_ptr(p) })
    }

    pub fn signal_end_of_input_stream(&self) -> Result<()> {
        check(
            unsafe { sys::AMediaCodec_signalEndOfInputStream(self.raw.as_ptr()) },
            "signalEndOfInputStream",
        )
    }

    /// The codec component name (e.g. `c2.android.avc.encoder`). `AMediaCodec_getName` is API 28+,
    /// so it is looked up at runtime; older devices report an empty name.
    pub fn name(&self) -> String {
        type GetName = unsafe extern "C" fn(
            *mut sys::AMediaCodec,
            *mut *mut std::ffi::c_char,
        ) -> sys::media_status_t;
        type ReleaseName = unsafe extern "C" fn(*mut sys::AMediaCodec, *mut std::ffi::c_char);
        let Ok(lib) = (unsafe { libloading::Library::new("libmediandk.so") }) else {
            return String::new();
        };
        let (Ok(get), Ok(release)) = (
            unsafe { lib.get::<GetName>(b"AMediaCodec_getName") },
            unsafe { lib.get::<ReleaseName>(b"AMediaCodec_releaseName") },
        ) else {
            return String::new();
        };
        let mut out: *mut std::ffi::c_char = std::ptr::null_mut();
        if unsafe { get(self.raw.as_ptr(), &mut out) } != sys::media_status_t::AMEDIA_OK
            || out.is_null()
        {
            return String::new();
        }
        let s = unsafe { std::ffi::CStr::from_ptr(out) }
            .to_string_lossy()
            .into_owned();
        unsafe { release(self.raw.as_ptr(), out) };
        s
    }
}

impl Drop for Codec {
    fn drop(&mut self) {
        unsafe {
            if self.started {
                sys::AMediaCodec_stop(self.raw.as_ptr());
            }
            sys::AMediaCodec_delete(self.raw.as_ptr());
        }
    }
}

// ------------------------------------------------------------------ muxer

pub struct Muxer {
    raw: NonNull<sys::AMediaMuxer>,
    _file: File,
    started: bool,
}

unsafe impl Send for Muxer {}

impl Muxer {
    pub fn mp4(path: &Path) -> Result<Self> {
        let file = File::create(path)
            .map_err(|e| MediaError(format!("create {}: {e}", path.display())))?;
        let raw = NonNull::new(unsafe {
            sys::AMediaMuxer_new(
                file.as_raw_fd(),
                sys::OutputFormat::AMEDIAMUXER_OUTPUT_FORMAT_MPEG_4,
            )
        })
        .ok_or_else(|| MediaError("AMediaMuxer_new".into()))?;
        Ok(Muxer {
            raw,
            _file: file,
            started: false,
        })
    }

    pub fn set_orientation(&self, degrees: i32) -> Result<()> {
        check(
            unsafe { sys::AMediaMuxer_setOrientationHint(self.raw.as_ptr(), degrees) },
            "setOrientationHint",
        )
    }

    pub fn add_track(&self, format: &MediaFormat) -> Result<usize> {
        let r = unsafe { sys::AMediaMuxer_addTrack(self.raw.as_ptr(), format.as_ptr()) };
        if r < 0 {
            Err(MediaError(format!("addTrack: {r}")))
        } else {
            Ok(r as usize)
        }
    }

    pub fn start(&mut self) -> Result<()> {
        check(
            unsafe { sys::AMediaMuxer_start(self.raw.as_ptr()) },
            "muxer start",
        )?;
        self.started = true;
        Ok(())
    }

    pub fn write(&self, track: usize, data: &[u8], pts_us: i64, flags: u32) -> Result<()> {
        let info = sys::AMediaCodecBufferInfo {
            offset: 0,
            size: data.len() as i32,
            presentationTimeUs: pts_us,
            flags,
        };
        check(
            unsafe {
                sys::AMediaMuxer_writeSampleData(self.raw.as_ptr(), track, data.as_ptr(), &info)
            },
            "writeSampleData",
        )
    }

    pub fn stop(&mut self) -> Result<()> {
        if self.started {
            self.started = false;
            check(
                unsafe { sys::AMediaMuxer_stop(self.raw.as_ptr()) },
                "muxer stop",
            )?;
        }
        Ok(())
    }
}

impl Drop for Muxer {
    fn drop(&mut self) {
        let _ = self.stop();
        unsafe { sys::AMediaMuxer_delete(self.raw.as_ptr()) };
    }
}
