//! Frame-accurate video decoding into an `AImageReader` (zero copy to the GPU).

use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use ndk::hardware_buffer::{HardwareBuffer, HardwareBufferUsage};
use ndk::media::image_reader::{AcquireResult, Image, ImageFormat, ImageReader};

use crate::android::ndkmedia::{
    Codec, Extractor, MediaError, Output, Seek, BUFFER_FLAG_END_OF_STREAM,
};
use crate::select::{Decision, FrameSelector};
use crate::yuv::{yuv420_to_rgba, Matrix, Plane};

/// How far ahead a request may be before seeking is cheaper than decoding forward.
const SEEK_AHEAD_US: i64 = 2_000_000;
const IO_TIMEOUT: Duration = Duration::from_millis(10);
const IMAGE_TIMEOUT: Duration = Duration::from_millis(500);
const MAX_STALL: Duration = Duration::from_secs(5);
/// How long a decoder setup may take to produce its first frame before the next setup is tried.
const FIRST_FRAME_BUDGET: Duration = Duration::from_secs(2);

/// Software decoders that ship with Android, by MIME type (Codec2 names, then OMX names on older
/// releases): the last resort when a device's default decoder never outputs a frame.
fn software_decoders(mime: &str) -> &'static [&'static str] {
    match mime {
        "video/avc" => &["c2.android.avc.decoder", "OMX.google.h264.decoder"],
        "video/hevc" => &["c2.android.hevc.decoder", "OMX.google.hevc.decoder"],
        "video/x-vnd.on2.vp8" => &["c2.android.vp8.decoder", "OMX.google.vp8.decoder"],
        "video/x-vnd.on2.vp9" => &["c2.android.vp9.decoder", "OMX.google.vp9.decoder"],
        "video/av01" => &["c2.android.av1.decoder", "c2.android.av1-dav1d.decoder"],
        "video/mp4v-es" => &["c2.android.mpeg4.decoder", "OMX.google.mpeg4.decoder"],
        "video/3gpp" => &["c2.android.h263.decoder", "OMX.google.h263.decoder"],
        _ => &[],
    }
}

/// One way to set up decoding: the reader's buffers and the codec (`None` = the default).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Setup {
    mode: ReaderMode,
    codec: Option<&'static str>,
}

/// Setups in the order they are tried: zero copy with the default decoder, CPU buffers with
/// the default decoder, then CPU buffers with each software decoder.
fn setups(mime: &str) -> Vec<Setup> {
    let mut v = vec![
        Setup {
            mode: ReaderMode::Hardware,
            codec: None,
        },
        Setup {
            mode: ReaderMode::CpuYuv,
            codec: None,
        },
    ];
    v.extend(software_decoders(mime).iter().map(|&n| Setup {
        mode: ReaderMode::CpuYuv,
        codec: Some(n),
    }));
    v
}

/// How decoded pictures reach the GPU.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ReaderMode {
    /// `PRIVATE` buffers imported as external textures (zero copy).
    Hardware,
    /// `YUV_420_888` buffers converted on the CPU and uploaded (devices that reject the above).
    CpuYuv,
}

/// A decoded frame. The hardware buffer stays valid while this lives.
pub struct DecodedFrame {
    pub image: Image,
    pub pts_us: i64,
    pub width: u32,
    pub height: u32,
    pub mode: ReaderMode,
}

impl DecodedFrame {
    pub fn hardware_buffer(&self) -> Result<HardwareBuffer, MediaError> {
        self.image
            .hardware_buffer()
            .map_err(|e| MediaError(format!("hardware buffer: {e:?}")))
    }

    /// Converts a `CpuYuv` frame to RGBA8 into `out` (resized as needed).
    pub fn to_rgba(
        &self,
        matrix: Matrix,
        full_range: bool,
        out: &mut Vec<u8>,
    ) -> Result<(), MediaError> {
        let err =
            |what: &str, e: ndk::media_error::MediaError| MediaError(format!("{what}: {e:?}"));
        let plane = |i: i32| -> Result<Plane<'_>, MediaError> {
            Ok(Plane {
                data: plane_data(&self.image, i)?,
                row_stride: self
                    .image
                    .plane_row_stride(i)
                    .map_err(|e| err("row stride", e))? as usize,
                pixel_stride: self
                    .image
                    .plane_pixel_stride(i)
                    .map_err(|e| err("pixel stride", e))? as usize,
            })
        };
        let (w, h) = (self.width as usize, self.height as usize);
        out.resize(w * h * 4, 0);
        yuv420_to_rgba(
            plane(0)?,
            plane(1)?,
            plane(2)?,
            w,
            h,
            matrix,
            full_range,
            out,
        );
        Ok(())
    }

    /// Whether the CPU can read this frame. Some vendor decoders (Qualcomm on Android 16) hand a
    /// YUV reader compressed buffers that cannot be locked: their planes come back null.
    pub fn readable(&self) -> bool {
        self.mode != ReaderMode::CpuYuv || (0..3).all(|i| plane_data(&self.image, i).is_ok())
    }
}

/// `Image::plane_data` without its undefined behaviour: ndk 0.9 builds a slice from whatever
/// pointer `AImage_getPlaneData` returns, and a null one aborts the app.
fn plane_data(image: &Image, plane: i32) -> Result<&[u8], MediaError> {
    const _: () = assert!(
        std::mem::size_of::<Image>() == std::mem::size_of::<std::ptr::NonNull<ndk_sys::AImage>>()
    );
    // SAFETY: `Image` is a single `NonNull<AImage>` (size checked above) that keeps the image
    // alive for the returned borrow.
    let raw: std::ptr::NonNull<ndk_sys::AImage> = unsafe { std::mem::transmute_copy(image) };
    let mut ptr = std::ptr::null_mut();
    let mut len = 0;
    let status = unsafe { ndk_sys::AImage_getPlaneData(raw.as_ptr(), plane, &mut ptr, &mut len) };
    if status != ndk_sys::media_status_t::AMEDIA_OK {
        return Err(MediaError(format!("plane data: {status:?}")));
    }
    if ptr.is_null() || len <= 0 {
        return Err(MediaError("plane data: not readable by the CPU".into()));
    }
    // SAFETY: a non-null pointer to `len` bytes that live as long as the image.
    Ok(unsafe { std::slice::from_raw_parts(ptr, len as usize) })
}

pub struct VideoDecoder {
    extractor: Extractor,
    codec: Codec,
    reader: ImageReader,
    track: usize,
    width: u32,
    height: u32,
    sample: Vec<u8>,
    input_done: bool,
    /// A decoded-but-unrendered output (codec buffer index) and its pts.
    pending: Option<(i64, usize)>,
    /// pts of the last frame handed out.
    last_pts: Option<i64>,
    current: Option<DecodedFrame>,
    mode: ReaderMode,
    pub matrix: Matrix,
    pub full_range: bool,
    path: PathBuf,
    /// Index into [`setups`] of the setup in use.
    setup: usize,
    setup_count: usize,
    /// A frame has reached the reader at least once (the setup works on this device).
    produced: bool,
    /// How long one request may wait on a silent decoder before it fails.
    pub stall: Duration,
}

impl Drop for VideoDecoder {
    fn drop(&mut self) {
        // Close the held image before its reader goes away: API 26's media library aborts the
        // process when an `AImageReader` is deleted with an image still open (fields would
        // otherwise drop in declaration order, reader first).
        self.current = None;
    }
}

impl VideoDecoder {
    /// Opens `path`, preferring zero-copy output with the default decoder.
    pub fn open(path: &Path) -> Result<Self, MediaError> {
        Self::open_from(path, 0)
    }

    /// Opens `path` for CPU conversion only: for GPUs that cannot sample the decoder's own
    /// buffers (no `GL_OES_EGL_image_external_essl3`), where zero-copy frames never draw.
    pub fn open_cpu(path: &Path) -> Result<Self, MediaError> {
        // Setup 0 is zero copy; every later one converts on the CPU (see `setups`).
        Self::open_from(path, 1)
    }

    /// Opens `path` with the first setup from `first` on that the platform accepts.
    fn open_from(path: &Path, first: usize) -> Result<Self, MediaError> {
        let mut last_err = MediaError("no decoder setup".into());
        let mut i = first;
        loop {
            match Self::open_setup(path, i) {
                Ok(Some(d)) => return Ok(d),
                Ok(None) => return Err(last_err),
                Err(e) => last_err = e,
            }
            i += 1;
        }
    }

    /// Opens `path` with setup `index`, or `Ok(None)` when there is no such setup.
    fn open_setup(path: &Path, index: usize) -> Result<Option<Self>, MediaError> {
        let extractor = Extractor::open(path)?;
        let (track, mut format) = (0..extractor.track_count())
            .find_map(|i| {
                let mut f = extractor.track_format(i)?;
                f.str("mime")
                    .filter(|m| m.starts_with("video/"))
                    .map(|_| ())?;
                Some((i, f))
            })
            .ok_or_else(|| MediaError("no video track".into()))?;
        let mime = format.str("mime").unwrap_or_default().to_owned();
        let width = format.i32("width").unwrap_or(0).max(1) as u32;
        let height = format.i32("height").unwrap_or(0).max(1) as u32;
        let matrix = Matrix::from_standard(format.i32("color-standard"), height);
        let full_range = format.i32("color-range") == Some(1);
        let all = setups(&mime);
        let Some(&setup) = all.get(index) else {
            return Ok(None);
        };
        extractor.select(track)?;
        // Zero copy where the platform allows it; some (e.g. API 26 emulators) reject PRIVATE
        // readers, so fall back to CPU-readable YUV.
        let hardware = match setup.mode {
            ReaderMode::Hardware => ImageReader::new_with_usage(
                width as i32,
                height as i32,
                ImageFormat::PRIVATE,
                HardwareBufferUsage::GPU_SAMPLED_IMAGE,
                4,
            )
            .ok(),
            ReaderMode::CpuYuv => None,
        };
        let (reader, mode) = match hardware {
            Some(r) => (r, ReaderMode::Hardware),
            None => (
                ImageReader::new(width as i32, height as i32, ImageFormat::YUV_420_888, 4)
                    .map_err(|e| MediaError(format!("ImageReader: {e:?}")))?,
                ReaderMode::CpuYuv,
            ),
        };
        let window = reader
            .window()
            .map_err(|e| MediaError(format!("ImageReader window: {e:?}")))?;
        let mut codec = match setup.codec {
            Some(name) => Codec::by_name(name)?,
            None => Codec::decoder(&mime)?,
        };
        codec.configure(&format, Some(&window), false)?;
        codec.start()?;
        Ok(Some(VideoDecoder {
            extractor,
            codec,
            reader,
            track,
            width,
            height,
            sample: vec![0; 4 << 20],
            input_done: false,
            pending: None,
            last_pts: None,
            current: None,
            mode,
            matrix,
            full_range,
            path: path.to_owned(),
            setup: index,
            setup_count: all.len(),
            produced: false,
            stall: MAX_STALL,
        }))
    }

    pub fn mode(&self) -> ReaderMode {
        self.mode
    }

    pub fn codec_name(&self) -> String {
        self.codec.name()
    }

    pub fn track(&self) -> usize {
        self.track
    }

    /// The frame shown at media time `t_us`: the last frame at or before it.
    pub fn frame_at(&mut self, t_us: i64) -> Result<&DecodedFrame, MediaError> {
        loop {
            let last = self.setup + 1 >= self.setup_count;
            // Until a setup has produced a frame, give it a short budget and move on to the next
            // one (zero copy, CPU buffers, then software decoders) when it stays silent.
            let budget = if self.produced || last {
                self.stall
            } else {
                FIRST_FRAME_BUDGET
            };
            let (outcome, unreadable) = match self.decode_to(t_us, budget) {
                Ok(f) if f.readable() => (Ok(()), false),
                Ok(_) => (
                    Err(MediaError(
                        "decoded frames are not readable by the CPU".into(),
                    )),
                    true,
                ),
                Err(e) => (Err(e), false),
            };
            match outcome {
                Ok(()) => return Ok(self.current.as_ref().unwrap()),
                // Some vendor decoders hand over unreadable buffers only now and then, so a
                // setup can fail after its first frame too.
                Err(e) if !last && (unreadable || !self.produced) => {
                    let path = self.path.clone();
                    let stall = self.stall;
                    *self = Self::open_from(&path, self.setup + 1)
                        .map_err(|e2| MediaError(format!("{}; fallback: {}", e.0, e2.0)))?;
                    self.stall = stall;
                }
                Err(e) => return Err(e),
            }
        }
    }

    fn decode_to(&mut self, t_us: i64, max_stall: Duration) -> Result<&DecodedFrame, MediaError> {
        if let (Some(cur), Some(last)) = (&self.current, self.last_pts) {
            let next_after = self.pending.map(|p| p.0);
            if t_us >= last
                && next_after.is_none_or(|n| t_us < n - crate::select::PTS_SLACK_US)
                && cur.pts_us == last
            {
                return Ok(self.current.as_ref().unwrap());
            }
        }
        let behind = self.last_pts.is_some_and(|l| t_us < l);
        let far = self.last_pts.is_none_or(|l| t_us - l > SEEK_AHEAD_US);
        if behind || far || self.last_pts.is_none() && self.pending.is_none() {
            self.seek(t_us)?;
        }
        let pending = self.pending.take();
        let mut sel = FrameSelector::with_pending(t_us, pending);
        let started = Instant::now();
        let show = loop {
            if started.elapsed() > max_stall {
                return Err(MediaError("decoder stalled".into()));
            }
            self.feed()?;
            match self.codec.dequeue_output(IO_TIMEOUT)? {
                Output::Buffer(info) => {
                    if info.flags & BUFFER_FLAG_END_OF_STREAM != 0 && info.size <= 0 {
                        self.codec.release_output(info.index, false);
                        match sel.finish() {
                            Some(idx) => break idx,
                            None => {
                                return self
                                    .current
                                    .as_ref()
                                    .ok_or_else(|| MediaError("no frames".into()))
                            }
                        }
                    }
                    match sel.offer(info.pts_us, info.index) {
                        Decision::Continue { drop } => {
                            if let Some(i) = drop {
                                self.codec.release_output(i, false);
                            }
                        }
                        Decision::Show { show, next } => {
                            self.pending = next;
                            break show;
                        }
                    }
                    if info.flags & BUFFER_FLAG_END_OF_STREAM != 0 {
                        match sel.finish() {
                            Some(idx) => break idx,
                            None => {
                                return self
                                    .current
                                    .as_ref()
                                    .ok_or_else(|| MediaError("no frames".into()))
                            }
                        }
                    }
                }
                Output::TryAgain | Output::FormatChanged | Output::BuffersChanged => {}
            }
        };
        // `show` is a codec buffer index; its pts is known by the selector's bookkeeping.
        self.render(show, t_us)
    }

    fn render(&mut self, index: usize, t_us: i64) -> Result<&DecodedFrame, MediaError> {
        // Drop the previous image first so the reader has room.
        self.current = None;
        self.codec.release_output(index, true);
        let started = Instant::now();
        let image = loop {
            match self.reader.acquire_latest_image() {
                Ok(AcquireResult::Image(img)) => break img,
                _ if started.elapsed() > IMAGE_TIMEOUT => {
                    return Err(MediaError("no image from decoder".into()))
                }
                _ => std::thread::sleep(Duration::from_millis(1)),
            }
        };
        let pts_us = image.timestamp().map(|ns| ns / 1000).unwrap_or(t_us);
        self.last_pts = Some(pts_us);
        self.produced = true;
        self.current = Some(DecodedFrame {
            image,
            pts_us,
            width: self.width,
            height: self.height,
            mode: self.mode,
        });
        Ok(self.current.as_ref().unwrap())
    }

    fn seek(&mut self, t_us: i64) -> Result<(), MediaError> {
        if let Some((_, i)) = self.pending.take() {
            self.codec.release_output(i, false);
        }
        if let Err(e) = self.codec.flush() {
            // Some vendor decoders fail a flush now and then (the S24's HEVC Main10 decoder,
            // status -10000); a fresh codec with the same setup starts clean.
            let (path, stall, produced) = (self.path.clone(), self.stall, self.produced);
            let reopened =
                Self::open_setup(&path, self.setup)?.ok_or_else(|| MediaError(e.0.clone()))?;
            *self = reopened;
            self.stall = stall;
            self.produced = produced;
        }
        self.extractor.seek(t_us.max(0), Seek::PreviousSync)?;
        self.input_done = false;
        self.last_pts = None;
        Ok(())
    }

    /// Queues compressed samples while the codec has free input buffers.
    fn feed(&mut self) -> Result<(), MediaError> {
        while !self.input_done {
            let Some(idx) = self.codec.dequeue_input(Duration::ZERO) else {
                break;
            };
            let buf = self.codec.input_buffer(idx);
            match self.extractor.read_sample(&mut self.sample) {
                Some(n) if n <= buf.len() => {
                    buf[..n].copy_from_slice(&self.sample[..n]);
                    self.codec
                        .queue_input(idx, n, self.extractor.sample_time(), 0)?;
                    self.extractor.advance();
                }
                Some(n) => {
                    return Err(MediaError(format!(
                        "sample of {n} bytes exceeds codec buffer {}",
                        buf.len()
                    )))
                }
                None => {
                    self.codec
                        .queue_input(idx, 0, 0, BUFFER_FLAG_END_OF_STREAM)?;
                    self.input_done = true;
                }
            }
        }
        Ok(())
    }
}
