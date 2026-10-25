//! Exports from Dart (ADR-0017): one background job at a time in any format, with progress,
//! cancel and an up-front size and time estimate. Options arrive as JSON (see [`Options`]).

use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::sync::Mutex;

use anyhow::{anyhow, bail, Result};
use mz_export::{AudioFormat, Container, ExportFormat, ExportSettings, StillFormat, VideoCodec};
use mz_model::Document;
use mz_time::FrameRate;
use serde::Deserialize;

use super::media::ExportSummary;
use super::project::with_session;

/// Export choices from the export screen. Absent sizes, rate and range follow the project.
#[flutter_rust_bridge::frb(ignore)]
#[derive(Clone, Debug, Default, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct Options {
    /// `mp4`, `mov`, `mkv`, `webm`, `gif`, `webp`, `pngSequence`, `png`, `jpeg`, `aac`, `flac`
    /// or `wav`.
    pub format: String,
    /// `avc`, `hevc`, `vp9` or `av1` for video.
    pub codec: Option<String>,
    pub ten_bit: bool,
    /// Leave the background out (formats with alpha; WebM VP9 becomes transparent video).
    pub transparent: bool,
    pub width: Option<u32>,
    pub height: Option<u32>,
    pub fps: Option<f64>,
    pub bitrate: Option<u32>,
    /// Multiplies the default bitrate (1 = standard, about 1.6 high, 3 master).
    pub quality: Option<f32>,
    pub start_ms: Option<i64>,
    pub end_ms: Option<i64>,
    pub gif_global_palette: Option<bool>,
    pub gif_dither: Option<bool>,
    /// Plays this many extra times; absent loops forever.
    pub repeat: Option<u16>,
    pub jpeg_quality: Option<u8>,
    /// The frame a still shows.
    pub at_ms: Option<i64>,
    /// A specific video encoder by name; absent lets the platform choose.
    pub encoder: Option<String>,
}

fn frame_rate(fps: f64) -> Result<FrameRate> {
    let known = [
        (23.976, FrameRate::FPS_23_976),
        (24.0, FrameRate::FPS_24),
        (25.0, FrameRate::FPS_25),
        (29.97, FrameRate::FPS_29_97),
        (30.0, FrameRate::FPS_30),
        (50.0, FrameRate::FPS_50),
        (59.94, FrameRate::FPS_59_94),
        (60.0, FrameRate::FPS_60),
        (120.0, FrameRate::FPS_120),
    ];
    if let Some((_, r)) = known.iter().find(|(f, _)| (f - fps).abs() < 0.01) {
        return Ok(*r);
    }
    FrameRate::new(fps.round().max(1.0) as u32, 1).map_err(|e| anyhow!("{e}"))
}

impl Options {
    pub(crate) fn settings(&self, doc: &Document) -> Result<ExportSettings> {
        let root = &doc.root;
        let codec = match &self.codec {
            Some(c) => VideoCodec::from_name(c).ok_or_else(|| anyhow!("unknown codec {c}"))?,
            None if self.format == "webm" => VideoCodec::Vp9,
            None => VideoCodec::Avc,
        };
        let video = |container| ExportFormat::Video {
            container,
            codec,
            ten_bit: self.ten_bit,
            alpha: self.transparent && container == Container::Webm,
        };
        let format = match self.format.as_str() {
            "mp4" => video(Container::Mp4),
            "mov" => video(Container::Mov),
            "mkv" => video(Container::Mkv),
            "webm" => video(Container::Webm),
            "gif" => ExportFormat::Gif {
                global_palette: self.gif_global_palette.unwrap_or(true),
                dither: self.gif_dither.unwrap_or(true),
                repeat: self.repeat,
            },
            "webp" => ExportFormat::Webp {
                loops: self.repeat.map_or(0, |r| r.saturating_add(1)),
            },
            "pngSequence" => ExportFormat::PngSequence,
            "png" | "jpeg" => ExportFormat::Still {
                format: if self.format == "png" {
                    StillFormat::Png
                } else {
                    StillFormat::Jpeg {
                        quality: self.jpeg_quality.unwrap_or(92),
                    }
                },
                at_ms: self.at_ms.unwrap_or(0),
            },
            "aac" => ExportFormat::Audio(AudioFormat::Aac),
            "flac" => ExportFormat::Audio(AudioFormat::Flac),
            "wav" => ExportFormat::Audio(AudioFormat::Wav),
            f => bail!("unknown format {f}"),
        };
        format.validate().map_err(|e| anyhow!(e))?;
        let start = self.start_ms.unwrap_or(0).clamp(0, root.duration - 1);
        let end = self
            .end_ms
            .unwrap_or(root.duration)
            .clamp(start + 1, root.duration);
        let mut rate = match self.fps {
            Some(f) => frame_rate(f)?,
            None => root.frame_rate,
        };
        // GIF frame delays are whole centiseconds of at least 2: above 50 fps frames would be
        // dropped while the estimate and summary still counted them.
        if matches!(format, ExportFormat::Gif { .. }) && rate.as_f64() > 50.0 {
            rate = FrameRate::FPS_50;
        }
        let mut s = ExportSettings::new(
            self.width.unwrap_or(root.width).max(2),
            self.height.unwrap_or(root.height).max(2),
            rate,
            start,
            end,
        );
        s.format = format;
        s.transparent = self.transparent;
        s.encoder = self.encoder.clone();
        s.bitrate = self.bitrate.or_else(|| {
            self.quality
                .map(|q| (s.default_bitrate() as f32 * q.clamp(0.25, 8.0)) as u32)
        });
        Ok(s)
    }
}

pub struct ExportEstimate {
    pub bytes: u64,
    pub seconds: f64,
    /// The output's file extension and MIME type.
    pub extension: String,
    pub mime: String,
}

/// Milliseconds per output megapixel-frame measured by the last export (0 = none yet).
static MS_PER_MPX: Mutex<f64> = Mutex::new(0.0);

/// Expected size and duration of an export with `options_json` of the open project.
#[flutter_rust_bridge::frb(sync)]
pub fn export_estimate(options_json: String) -> Result<ExportEstimate> {
    let o: Options = serde_json::from_str(&options_json)?;
    with_session(|s, _| {
        let st = o.settings(s.document())?;
        Ok(estimate(&st))
    })
}

/// Free bytes on the file system holding `path`, when the system says.
fn free_space(path: &Path) -> Option<u64> {
    use std::os::unix::ffi::OsStrExt;
    let dir = path.parent()?;
    let c = std::ffi::CString::new(dir.as_os_str().as_bytes()).ok()?;
    let mut st: libc::statvfs = unsafe { std::mem::zeroed() };
    (unsafe { libc::statvfs(c.as_ptr(), &mut st) } == 0)
        .then(|| st.f_bavail as u64 * st.f_frsize as u64)
}

/// Refuses an export that cannot fit: videos are written to a journal first and then muxed,
/// so for a moment they need about twice their size.
fn check_room(s: &ExportSettings, out: &Path) -> Result<()> {
    let Some(free) = free_space(out) else {
        return Ok(());
    };
    let need = estimate(s).bytes as f64
        * if matches!(s.format, ExportFormat::Video { .. }) {
            2.0
        } else {
            1.1
        };
    if (free as f64) < need {
        bail!(
            "disk full: this export needs about {} MB and {} MB are free",
            (need / 1e6).ceil(),
            free / 1_000_000
        );
    }
    Ok(())
}

pub(crate) fn estimate(s: &ExportSettings) -> ExportEstimate {
    let secs = (s.end - s.start) as f64 / 1000.0;
    let (w, h) = s.encoded_size();
    let px = w as f64 * h as f64;
    let frames = s.frame_count() as f64;
    let bytes = match s.format {
        ExportFormat::Video { .. } => (s.bitrate() as f64 + s.audio_bitrate as f64) * secs / 8.0,
        ExportFormat::Gif { .. } => px * frames * 0.25,
        ExportFormat::Webp { .. } => px * frames * 0.6,
        ExportFormat::PngSequence => px * frames * 1.2,
        ExportFormat::Still {
            format: StillFormat::Png,
            ..
        } => px * 1.5,
        ExportFormat::Still { .. } => px * 0.25,
        ExportFormat::Audio(AudioFormat::Aac) => s.audio_bitrate as f64 * secs / 8.0,
        ExportFormat::Audio(AudioFormat::Flac) => 90_000.0 * secs,
        ExportFormat::Audio(AudioFormat::Wav) => 192_000.0 * secs,
    };
    let rendered = match s.format {
        ExportFormat::Still { .. } => 1.0,
        ExportFormat::Audio(_) => 0.0,
        _ => frames,
    };
    let measured = *MS_PER_MPX.lock().unwrap_or_else(|p| p.into_inner());
    // Before a first export, assume about 12 ms per megapixel-frame (a mid-range phone).
    let per = if measured > 0.0 { measured } else { 12.0 };
    let image_cost = match s.format {
        ExportFormat::Gif { .. } | ExportFormat::Webp { .. } | ExportFormat::PngSequence => 3.0,
        _ => 1.0,
    };
    let seconds = rendered * px / 1e6 * per * image_cost / 1000.0 + secs * 0.02;
    ExportEstimate {
        bytes: bytes as u64,
        seconds,
        extension: s.format.extension().into(),
        mime: s.format.mime().into(),
    }
}

pub struct ExportStatus {
    /// `idle`, `running`, `done`, `failed` or `cancelled`.
    pub state: String,
    pub done: u32,
    pub total: u32,
    pub out_path: String,
    pub error: Option<String>,
    pub summary: Option<ExportSummary>,
    /// `render`, `encode`, `audio`, `package` or `verify` while running.
    pub stage: String,
    /// Bytes written so far.
    pub bytes: i64,
    /// Frames per second since the job started.
    pub fps: f64,
    /// When failed: `storageFull`, `encoderStalled`, `encoderSetup`, `render` or `unknown`.
    pub failure: Option<String>,
    /// When failed: fixes worth offering, best first (`softwareEncoder`, `lowerTo1080p`,
    /// `switchToH264`, `freeSpace`, `tryAgain`).
    pub fixes: Vec<String>,
}

/// A small copy of the frame an export has just written, for the export screen.
pub struct ExportPreview {
    /// Increases with every new preview.
    pub seq: u32,
    /// 1-based frame number.
    pub frame: u32,
    pub width: u32,
    pub height: u32,
    /// Top-down RGBA8.
    pub rgba: Vec<u8>,
}

struct Job {
    state: String,
    out: String,
    error: Option<String>,
    summary: Option<ExportSummary>,
    started: std::time::Instant,
    failure: Option<(
        mz_export::failure::FailureKind,
        Vec<mz_export::failure::Fix>,
    )>,
}

static STAGE: Mutex<&'static str> = Mutex::new("");
static BYTES: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
/// Tallest preview the screen wants (0 = none, as in Turbo mode).
static PREVIEW_MAX: AtomicU32 = AtomicU32::new(270);
static PREVIEW: Mutex<Option<ExportPreview>> = Mutex::new(None);

/// Routes the running export's telemetry into the statics above.
struct Telemetry {
    last_preview: Option<std::time::Instant>,
}

impl mz_export::report::Sink for Telemetry {
    fn stage(&mut self, stage: mz_export::report::Stage) {
        *STAGE.lock().unwrap_or_else(|p| p.into_inner()) = stage.name();
    }

    fn bytes(&mut self, bytes: u64) {
        BYTES.store(bytes, Ordering::Relaxed);
    }

    fn cancelled(&mut self) -> bool {
        CANCEL.load(Ordering::Relaxed)
    }

    fn preview_due(&mut self) -> Option<u32> {
        let max = PREVIEW_MAX.load(Ordering::Relaxed);
        let due = self
            .last_preview
            .is_none_or(|t| t.elapsed() >= std::time::Duration::from_millis(250));
        (max > 0 && due).then_some(max)
    }

    fn preview(&mut self, frame: u32, width: u32, height: u32, rgba: Vec<u8>) {
        self.last_preview = Some(std::time::Instant::now());
        let mut g = PREVIEW.lock().unwrap_or_else(|p| p.into_inner());
        let seq = g.as_ref().map_or(1, |p| p.seq + 1);
        *g = Some(ExportPreview {
            seq,
            frame,
            width,
            height,
            rgba,
        });
    }
}

/// How tall the live previews of a running export should be; 0 turns them off (Turbo).
#[flutter_rust_bridge::frb(sync)]
pub fn export_set_preview(max_height: u32) {
    PREVIEW_MAX.store(max_height.min(1080), Ordering::Relaxed);
}

/// The newest preview of the running export, if newer than `after` (a previous `seq`).
#[flutter_rust_bridge::frb(sync)]
pub fn export_preview(after: u32) -> Option<ExportPreview> {
    let g = PREVIEW.lock().unwrap_or_else(|p| p.into_inner());
    g.as_ref().filter(|p| p.seq > after).map(|p| ExportPreview {
        seq: p.seq,
        frame: p.frame,
        width: p.width,
        height: p.height,
        rgba: p.rgba.clone(),
    })
}

static JOB: Mutex<Option<Job>> = Mutex::new(None);
static DONE: AtomicU32 = AtomicU32::new(0);
static TOTAL: AtomicU32 = AtomicU32::new(0);
static CANCEL: AtomicBool = AtomicBool::new(false);
/// Test hook: stop the next job after this many frames as if the process died (0 = off).
static KILL_AFTER: AtomicU32 = AtomicU32::new(0);

/// Device tests: the next export stops after `frames` frames and keeps its journal, as a
/// killed app would; starting the same export again resumes it.
#[flutter_rust_bridge::frb(sync)]
pub fn export_debug_kill_after(frames: u32) {
    KILL_AFTER.store(frames, Ordering::Relaxed);
}

fn set_job(f: impl FnOnce(&mut Option<Job>)) {
    f(&mut JOB.lock().unwrap_or_else(|p| p.into_inner()));
}

#[flutter_rust_bridge::frb(sync)]
pub fn export_status() -> ExportStatus {
    let g = JOB.lock().unwrap_or_else(|p| p.into_inner());
    match &*g {
        None => ExportStatus {
            state: "idle".into(),
            done: 0,
            total: 0,
            out_path: String::new(),
            error: None,
            summary: None,
            stage: String::new(),
            bytes: 0,
            fps: 0.0,
            failure: None,
            fixes: Vec::new(),
        },
        Some(j) => {
            let done = DONE.load(Ordering::Relaxed);
            let secs = j.started.elapsed().as_secs_f64();
            ExportStatus {
                state: j.state.clone(),
                done,
                total: TOTAL.load(Ordering::Relaxed),
                out_path: j.out.clone(),
                error: j.error.clone(),
                summary: j.summary.clone(),
                stage: STAGE.lock().unwrap_or_else(|p| p.into_inner()).to_string(),
                bytes: BYTES.load(Ordering::Relaxed) as i64,
                fps: if secs > 0.0 { done as f64 / secs } else { 0.0 },
                failure: j.failure.as_ref().map(|(k, _)| k.name().to_string()),
                fixes: j
                    .failure
                    .as_ref()
                    .map(|(_, f)| f.iter().map(|x| x.name().to_string()).collect())
                    .unwrap_or_default(),
            }
        }
    }
}

#[flutter_rust_bridge::frb(sync)]
pub fn export_cancel() {
    CANCEL.store(true, Ordering::Relaxed);
}

/// What an export needs, captured from the session on the calling thread.
#[flutter_rust_bridge::frb(ignore)]
pub(crate) struct Inputs {
    pub doc: std::sync::Arc<Document>,
    #[cfg_attr(not(target_os = "android"), allow(dead_code))]
    pub video: std::collections::HashMap<mz_model::Id, PathBuf>,
    pub audio_pcm: std::collections::HashMap<mz_model::Id, PathBuf>,
}

/// Starts exporting the open project to `out_path` in the background; poll [`export_status`].
#[flutter_rust_bridge::frb(sync)]
pub fn export_start(options_json: String, out_path: String) -> Result<()> {
    let o: Options = serde_json::from_str(&options_json)?;
    {
        let g = JOB.lock().unwrap_or_else(|p| p.into_inner());
        if g.as_ref().is_some_and(|j| j.state == "running") {
            bail!("an export is already running");
        }
    }
    let (settings, inputs, key) = with_session(|s, cache| {
        let doc = s.document().clone();
        let settings = o.settings(&doc)?;
        let key = journal_key(&doc, &options_json);
        let mut video = std::collections::HashMap::new();
        let mut audio_pcm = std::collections::HashMap::new();
        let mut undecoded = Vec::new();
        for (id, m) in &doc.media {
            let path = s.media_path(*id);
            if let Some(p) = &path {
                video.insert(*id, p.clone());
            }
            let pcm = super::project::pcm_cache(cache, &m.sha256);
            if pcm.exists() {
                audio_pcm.insert(*id, pcm);
            } else if let (true, Some(p)) = (m.has_audio, path) {
                undecoded.push((*id, p, pcm));
            }
        }
        Ok((
            settings,
            Inputs {
                doc,
                video,
                audio_pcm,
            },
            key,
            undecoded,
        ))
    })
    .and_then(|(s, mut i, k, undecoded)| {
        // Decoded audio lives in the cache, which can be cleared: an export must not go out
        // silent because of that, so missing decodes are made first (the preview gets them too).
        for (id, src, dst) in undecoded {
            super::project::decode_audio(&src, &dst)
                .map_err(|e| anyhow!("audio could not be decoded for the export: {e}"))?;
            if dst.exists() {
                i.audio_pcm.insert(id, dst);
            }
        }
        Ok((s, i, k))
    })?;
    check_room(&settings, Path::new(&out_path))?;
    CANCEL.store(false, Ordering::Relaxed);
    DONE.store(0, Ordering::Relaxed);
    TOTAL.store(0, Ordering::Relaxed);
    BYTES.store(0, Ordering::Relaxed);
    *STAGE.lock().unwrap_or_else(|p| p.into_inner()) = "";
    *PREVIEW.lock().unwrap_or_else(|p| p.into_inner()) = None;
    set_job(|j| {
        *j = Some(Job {
            state: "running".into(),
            out: out_path.clone(),
            error: None,
            summary: None,
            started: std::time::Instant::now(),
            failure: None,
        })
    });
    let spawned = std::thread::Builder::new()
        .name("mz-export".into())
        .spawn(move || {
            let started = std::time::Instant::now();
            let kill_after = KILL_AFTER.swap(0, Ordering::Relaxed);
            let killed = AtomicBool::new(false);
            let progress = |done: u32, total: u32| {
                DONE.store(done, Ordering::Relaxed);
                TOTAL.store(total, Ordering::Relaxed);
                if kill_after > 0 && done >= kill_after {
                    killed.store(true, Ordering::Relaxed);
                    return false;
                }
                !CANCEL.load(Ordering::Relaxed)
            };
            let sink = Box::new(Telemetry { last_preview: None });
            let r = mz_export::report::with_sink(sink, || {
                run(&settings, inputs, Path::new(&out_path), key, progress)
            });
            let cancelled = CANCEL.load(Ordering::Relaxed);
            let killed = killed.load(Ordering::Relaxed);
            if r.is_ok() {
                let (w, h) = settings.encoded_size();
                let mpx = w as f64 * h as f64 / 1e6 * settings.frame_count().max(1) as f64;
                if settings.format.has_video() && mpx > 0.0 {
                    *MS_PER_MPX.lock().unwrap_or_else(|p| p.into_inner()) =
                        started.elapsed().as_millis() as f64 / mpx;
                }
            } else if !killed {
                // Failed and cancelled exports start over; only a killed process, or a full
                // disk (the user can free space and resume), leaves its journal behind.
                let full = r.as_ref().is_err_and(|e| {
                    mz_export::failure::classify(&e.to_string(), &settings).0
                        == mz_export::failure::FailureKind::StorageFull
                });
                let _ = std::fs::remove_file(&out_path);
                if !full {
                    let _ = std::fs::remove_file(mz_export::journal::journal_path(Path::new(
                        &out_path,
                    )));
                }
            }
            set_job(|j| {
                if let Some(j) = j {
                    match r {
                        Ok(s) => {
                            j.state = "done".into();
                            j.summary = Some(s);
                        }
                        Err(_) if cancelled => j.state = "cancelled".into(),
                        Err(_) if killed => {
                            j.state = "failed".into();
                            j.error = Some("killed (test hook)".into());
                        }
                        Err(e) => {
                            j.state = "failed".into();
                            j.failure =
                                Some(mz_export::failure::classify(&e.to_string(), &settings));
                            j.error = Some(e.to_string());
                        }
                    }
                }
            });
        });
    if let Err(e) = spawned {
        // Otherwise the job would read "running" forever and block every later export.
        set_job(|j| *j = None);
        return Err(e.into());
    }
    Ok(())
}

fn summary(
    frames: u32,
    audio_frames: u64,
    elapsed_ms: u64,
    bytes: u64,
    s: &ExportSettings,
) -> ExportSummary {
    let (width, height) = s.encoded_size();
    ExportSummary {
        frames,
        audio_frames,
        encoder: "motionZ".into(),
        elapsed_ms,
        bytes,
        width,
        height,
        bitrate: 0,
        media_errors: Vec::new(),
    }
}

/// A name for this export of the open project: the same document with the same options gives
/// the same key, so the screen can reuse a finished file or resume an interrupted one.
#[flutter_rust_bridge::frb(sync)]
pub fn export_key(options_json: String) -> Result<String> {
    with_session(|s, _| Ok(format!("{:016x}", journal_key(s.document(), &options_json))))
}

/// Names an export's journal: the same document exported with the same options to the same
/// file resumes; anything else starts over.
fn journal_key(doc: &Document, options_json: &str) -> u64 {
    use std::hash::{DefaultHasher, Hash, Hasher};
    let mut h = DefaultHasher::new();
    serde_json::to_string(doc).unwrap_or_default().hash(&mut h);
    options_json.hash(&mut h);
    env!("CARGO_PKG_VERSION").hash(&mut h);
    h.finish()
}

fn run(
    s: &ExportSettings,
    inputs: Inputs,
    out: &Path,
    key: u64,
    progress: impl FnMut(u32, u32) -> bool,
) -> Result<ExportSummary> {
    match s.format {
        ExportFormat::Audio(AudioFormat::Wav | AudioFormat::Flac) => {
            let mut sources = mz_audio::source::PcmFileProvider::default();
            for (id, path) in &inputs.audio_pcm {
                sources
                    .files
                    .insert(*id, mz_audio::pcmfile::PcmFile::open(path)?);
            }
            let r = mz_export::audio::export_audio(&inputs.doc, s, out, &mut sources, progress)
                .map_err(|e| anyhow!("{e}"))?;
            Ok(summary(0, r.frames, r.elapsed_ms, r.bytes, s))
        }
        ExportFormat::Gif { .. }
        | ExportFormat::Webp { .. }
        | ExportFormat::PngSequence
        | ExportFormat::Still { .. } => run_images(s, inputs, out, progress),
        _ => run_codec(s, inputs, out, key, progress),
    }
}

#[cfg(target_os = "android")]
pub(crate) fn run_images(
    s: &ExportSettings,
    inputs: Inputs,
    out: &Path,
    progress: impl FnMut(u32, u32) -> bool,
) -> Result<ExportSummary> {
    use mz_gpu::android_image::HardwareBufferImporter;
    use mz_gpu::egl::{EglContext, Target};
    let ctx = EglContext::new(Target::Headless).map_err(|e| anyhow!("EGL: {e}"))?;
    let gpu =
        unsafe { mz_gpu::Gpu::new(|n| ctx.get_proc_address(n)) }.map_err(|e| anyhow!("{e}"))?;
    let importer = HardwareBufferImporter::new(&ctx).map_err(|e| anyhow!("{e}"))?;
    let max = gpu.caps().max_texture_size;
    let mut provider = mz_media::android::AndroidMediaProvider::new(importer, inputs.video, max);
    let mut r = mz_render::Renderer::new(gpu);
    r.fonts = crate::fonts_state::current();
    let res =
        mz_export::images::export_images(&inputs.doc, s, out, &mut r, &mut provider, progress);
    provider.release(&r.gpu);
    let rep = res.map_err(|e| anyhow!("{e}"))?;
    Ok(summary(rep.frames, 0, rep.elapsed_ms, rep.bytes, s))
}

#[cfg(not(target_os = "android"))]
pub(crate) fn run_images(
    s: &ExportSettings,
    inputs: Inputs,
    out: &Path,
    progress: impl FnMut(u32, u32) -> bool,
) -> Result<ExportSummary> {
    use mz_gpu::egl::{EglContext, Target};
    struct NoImages;
    impl mz_render::ImageProvider for NoImages {
        fn image(&mut self, _: mz_model::Id) -> Option<(u32, u32, Vec<u8>)> {
            None
        }
    }
    let ctx = EglContext::new(Target::Headless).map_err(|e| anyhow!("EGL: {e}"))?;
    let gpu =
        unsafe { mz_gpu::Gpu::new(|n| ctx.get_proc_address(n)) }.map_err(|e| anyhow!("{e}"))?;
    let mut r = mz_render::Renderer::new(gpu);
    let rep =
        mz_export::images::export_images(&inputs.doc, s, out, &mut r, &mut NoImages, progress)
            .map_err(|e| anyhow!("{e}"))?;
    Ok(summary(rep.frames, 0, rep.elapsed_ms, rep.bytes, s))
}

#[cfg(target_os = "android")]
fn run_codec(
    s: &ExportSettings,
    inputs: Inputs,
    out: &Path,
    key: u64,
    progress: impl FnMut(u32, u32) -> bool,
) -> Result<ExportSummary> {
    use mz_export::android::{export_aac, export_alpha_webm, export_video, MediaFiles};
    let files = MediaFiles {
        video: inputs.video,
        audio_pcm: inputs.audio_pcm,
        fonts: Some(crate::fonts_state::current()),
    };
    let r = match s.format {
        ExportFormat::Audio(AudioFormat::Aac) => {
            export_aac(&inputs.doc, s, out, files, key, progress)
        }
        ExportFormat::Video { alpha: true, .. } => {
            export_alpha_webm(&inputs.doc, s, out, files, key, progress)
        }
        _ => export_video(&inputs.doc, s, out, files, key, progress),
    }
    .map_err(|e| anyhow!("{e}"))?;
    Ok(ExportSummary {
        frames: r.frames,
        audio_frames: r.audio_frames,
        encoder: r.encoder,
        elapsed_ms: r.elapsed_ms,
        bytes: r.bytes,
        width: r.width,
        height: r.height,
        bitrate: r.bitrate,
        media_errors: r.media_errors,
    })
}

#[cfg(not(target_os = "android"))]
fn run_codec(
    _: &ExportSettings,
    _: Inputs,
    _: &Path,
    _: u64,
    _: impl FnMut(u32, u32) -> bool,
) -> Result<ExportSummary> {
    bail!("video and AAC export need Android's codecs")
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::api::project::*;

    fn wait() -> ExportStatus {
        let until = std::time::Instant::now() + std::time::Duration::from_secs(60);
        loop {
            let s = export_status();
            if s.state != "running" || std::time::Instant::now() > until {
                return s;
            }
            std::thread::sleep(std::time::Duration::from_millis(20));
        }
    }

    #[test]
    fn exports_last_exactly_as_long_as_the_content() {
        let _serial = crate::api::project::tests::SERIAL
            .lock()
            .unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-length-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let pid = projects_create(
            "L".into(),
            108,
            192,
            30.0,
            10_000,
            0x203040ff,
            "project".into(),
        )
        .unwrap();
        project_open(pid, 32).unwrap();
        let v = edit_add_shape("ellipse".into(), 0).unwrap();
        let shape = v.elements[0].id.clone();
        assert_eq!(v.duration_ms, 5_000, "the project hugs its only clip");

        // A clip past the old 10 s end: playback and export follow it (ADR-0023).
        let v = edit_trim(shape.clone(), false, 25_000, false).unwrap();
        assert_eq!(v.duration_ms, 25_000);
        let wav = root.join("long.wav");
        export_start(r#"{"format":"wav"}"#.into(), wav.to_string_lossy().into()).unwrap();
        let s = wait();
        assert_eq!(s.state, "done", "{:?}", s.error);
        assert_eq!(s.summary.unwrap().audio_frames, 25 * 48_000);

        // No minimum: a 3 s project exports 3 s.
        let v = edit_trim(shape, false, 3_000, false).unwrap();
        assert_eq!(v.duration_ms, 3_000);
        export_start(r#"{"format":"wav"}"#.into(), wav.to_string_lossy().into()).unwrap();
        let s = wait();
        assert_eq!(s.summary.unwrap().audio_frames, 3 * 48_000);

        // Undo brings the 25 s back.
        assert_eq!(edit_undo().unwrap().duration_ms, 25_000);
        project_close().unwrap();
        let _ = std::fs::remove_dir_all(&root);
    }

    #[test]
    fn exports_that_cannot_fit_are_refused_up_front() {
        let out = std::env::temp_dir().join("mz-room.wav");
        let mut s = ExportSettings::new(64, 64, FrameRate::FPS_30, 0, 1000);
        s.format = ExportFormat::Audio(AudioFormat::Wav);
        assert!(free_space(&out).is_some());
        assert!(check_room(&s, &out).is_ok());
        // About 19 PB of WAV.
        s.end = i64::MAX / 1_000_000;
        let e = check_room(&s, &out).unwrap_err().to_string();
        assert!(e.starts_with("disk full"), "{e}");
    }

    #[test]
    fn gifs_export_at_most_fifty_frames_a_second() {
        let doc = Document::new("d", 640, 360, FrameRate::FPS_60, 1000, 0, "t");
        let o: Options = serde_json::from_str(r#"{"format":"gif"}"#).unwrap();
        assert_eq!(o.settings(&doc).unwrap().frame_rate, FrameRate::FPS_50);
        let o: Options = serde_json::from_str(r#"{"format":"mp4"}"#).unwrap();
        assert_eq!(o.settings(&doc).unwrap().frame_rate, FrameRate::FPS_60);
    }

    #[test]
    fn options_can_name_an_encoder() {
        let doc = Document::new("d", 1280, 720, FrameRate::FPS_30, 1000, 0, "t");
        let o: Options =
            serde_json::from_str(r#"{"format":"mp4","encoder":"c2.android.avc.encoder"}"#).unwrap();
        let s = o.settings(&doc).unwrap();
        assert_eq!(s.encoder.as_deref(), Some("c2.android.avc.encoder"));
        let o: Options = serde_json::from_str(r#"{"format":"mp4"}"#).unwrap();
        assert_eq!(o.settings(&doc).unwrap().encoder, None);
    }

    #[test]
    fn jobs_run_in_the_background_with_estimates() {
        let _serial = crate::api::project::tests::SERIAL
            .lock()
            .unwrap_or_else(|p| p.into_inner());
        let root = std::env::temp_dir().join(format!("mz-ffi-export-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        projects_init(
            root.join("users/local").to_string_lossy().into(),
            root.join("cache").to_string_lossy().into(),
            "dev".into(),
        )
        .unwrap();
        let pid = projects_create(
            "E".into(),
            108,
            192,
            30.0,
            1000,
            0x203040ff,
            "project".into(),
        )
        .unwrap();
        project_open(pid, 32).unwrap();
        edit_add_shape("ellipse".into(), 0).unwrap();

        let k = export_key(r#"{"format":"mp4"}"#.into()).unwrap();
        assert_eq!(k.len(), 16);
        assert_eq!(k, export_key(r#"{"format":"mp4"}"#.into()).unwrap());
        assert_ne!(k, export_key(r#"{"format":"mov"}"#.into()).unwrap());
        let e = export_estimate(r#"{"format":"mp4"}"#.into()).unwrap();
        assert_eq!(
            (e.extension.as_str(), e.mime.as_str()),
            ("mp4", "video/mp4")
        );
        assert!(e.bytes > 0 && e.seconds > 0.0);
        assert!(export_estimate(r#"{"format":"webm","codec":"avc"}"#.into()).is_err());

        let wav = root.join("a.wav");
        export_start(r#"{"format":"wav"}"#.into(), wav.to_string_lossy().into()).unwrap();
        let s = wait();
        assert_eq!(s.state, "done", "{:?}", s.error);
        assert_eq!(s.summary.unwrap().audio_frames, 48_000);
        assert_eq!(std::fs::metadata(&wav).unwrap().len(), 44 + 48_000 * 4);

        let gif = root.join("a.gif");
        export_start(
            r#"{"format":"gif","width":54,"height":96,"fps":10}"#.into(),
            gif.to_string_lossy().into(),
        )
        .unwrap();
        let s = wait();
        assert_eq!(s.state, "done", "{:?}", s.error);
        assert_eq!((s.done, s.total), (10, 10));
        assert_eq!(&std::fs::read(&gif).unwrap()[..6], b"GIF89a");
        assert_eq!(s.stage, "verify");
        assert_eq!(s.bytes as u64, std::fs::metadata(&gif).unwrap().len());
        assert!(s.fps > 0.0);
        let p = export_preview(0).expect("the first frame is previewed");
        assert_eq!((p.width, p.height, p.rgba.len()), (54, 96, 54 * 96 * 4));
        assert!(export_preview(p.seq).is_none(), "nothing newer");

        // Turbo: no previews at all.
        export_set_preview(0);
        export_start(
            r#"{"format":"gif","width":54,"height":96,"fps":10}"#.into(),
            gif.to_string_lossy().into(),
        )
        .unwrap();
        assert_eq!(wait().state, "done");
        assert!(export_preview(0).is_none());
        export_set_preview(270);

        // Video needs MediaCodec: on the host the job fails cleanly and leaves no file.
        let mp4 = root.join("a.mp4");
        export_start(r#"{"format":"mp4"}"#.into(), mp4.to_string_lossy().into()).unwrap();
        let s = wait();
        assert_eq!(s.state, "failed");
        assert!(!mp4.exists());
        assert_eq!(s.failure.as_deref(), Some("unknown"));
        assert_eq!(s.fixes, ["tryAgain"]);
        project_close().unwrap();
        let _ = std::fs::remove_dir_all(&root);
    }
}
