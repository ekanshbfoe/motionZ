use std::ffi::c_void;
use std::sync::mpsc::{self, Receiver, RecvTimeoutError, Sender};
use std::sync::{Arc, Mutex};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

use mz_gpu::egl::{EglContext, Target};
use mz_gpu::{Format, Gpu, RenderTarget};
use std::collections::HashMap;
use std::path::PathBuf;

use mz_model::{Document, Id};
use mz_perf::{Governor, GovernorConfig, Knobs};
use mz_render::{ImageProvider, NoImages, RenderRequest, Renderer};

use crate::stats::{FrameTimes, PlayerStats};

/// Where frames go.
pub enum Output {
    /// An `ANativeWindow*` (already acquired; released by the caller after `Player` drops).
    Window(*mut c_void),
    /// An offscreen target of this size (host tests, benchmarks).
    Offscreen(u32, u32),
}

// The window pointer is only dereferenced by EGL on the render thread.
struct SendOutput(Output);
unsafe impl Send for SendOutput {}

#[derive(Debug)]
pub enum PlayerError {
    Start(String),
    Stopped,
}

/// The longest a preview frame waits on a silent video decoder before it gives up (and backs
/// off); exports wait longer.
#[cfg(target_os = "android")]
const PREVIEW_DECODE_STALL: Duration = Duration::from_millis(1500);
/// Audio device losses tolerated before playback carries on without sound.
#[cfg(target_os = "android")]
const MAX_AUDIO_LOSSES: u32 = 3;

impl std::fmt::Display for PlayerError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            PlayerError::Start(m) => write!(f, "player failed to start: {m}"),
            PlayerError::Stopped => f.write_str("player stopped"),
        }
    }
}

impl std::error::Error for PlayerError {}

enum Cmd {
    Document(Arc<Document>),
    Play,
    Pause,
    Seek(f64),
    Resize(u32, u32),
    Policy(Knobs),
    AudioSources(HashMap<Id, PathBuf>),
    MediaPaths(HashMap<Id, PathBuf>),
    Fonts(mz_render::FontStore),
    /// Reads one pixel (top-down coordinates) of the next rendered frame.
    Probe(u32, u32, Sender<[u8; 4]>),
    Quit,
}

pub struct Player {
    tx: Sender<Cmd>,
    stats: Arc<Mutex<PlayerStats>>,
    thread: Option<JoinHandle<()>>,
}

impl Player {
    pub fn spawn(output: Output, size: (u32, u32)) -> Result<Player, PlayerError> {
        let (tx, rx) = mpsc::channel();
        let stats = Arc::new(Mutex::new(PlayerStats {
            output: size,
            ..Default::default()
        }));
        let (ready_tx, ready_rx) = mpsc::channel();
        let out = SendOutput(output);
        let st = stats.clone();
        let crashed = stats.clone();
        let thread = std::thread::Builder::new()
            .name("mz-render".into())
            .spawn(move || {
                let out = out;
                match Loop::new(out.0, size, st) {
                    Ok(mut l) => {
                        let _ = ready_tx.send(Ok(()));
                        // A panic would end the thread silently and freeze the preview: keep
                        // its message for the UI and test reports.
                        let run = std::panic::AssertUnwindSafe(|| l.run(rx));
                        if let Err(p) = std::panic::catch_unwind(run) {
                            let msg = p
                                .downcast_ref::<&str>()
                                .map(|s| s.to_string())
                                .or_else(|| p.downcast_ref::<String>().cloned())
                                .unwrap_or_default();
                            let mut s = crashed.lock().unwrap_or_else(|e| e.into_inner());
                            s.last_error = Some(format!("render thread stopped: {msg}"));
                        }
                    }
                    Err(e) => {
                        let _ = ready_tx.send(Err(e));
                    }
                }
            })
            .map_err(|e| PlayerError::Start(e.to_string()))?;
        match ready_rx.recv() {
            Ok(Ok(())) => Ok(Player {
                tx,
                stats,
                thread: Some(thread),
            }),
            Ok(Err(e)) => Err(PlayerError::Start(e)),
            Err(_) => Err(PlayerError::Start("render thread exited".into())),
        }
    }

    fn send(&self, c: Cmd) -> Result<(), PlayerError> {
        self.tx.send(c).map_err(|_| PlayerError::Stopped)
    }

    pub fn set_document(&self, doc: Arc<Document>) -> Result<(), PlayerError> {
        self.send(Cmd::Document(doc))
    }

    pub fn play(&self) -> Result<(), PlayerError> {
        self.send(Cmd::Play)
    }

    pub fn pause(&self) -> Result<(), PlayerError> {
        self.send(Cmd::Pause)
    }

    pub fn seek(&self, ms: f64) -> Result<(), PlayerError> {
        self.send(Cmd::Seek(ms))
    }

    /// Decoded-audio caches for the document's media (enables audio playback and the audio clock).
    pub fn set_audio_sources(&self, sources: HashMap<Id, PathBuf>) -> Result<(), PlayerError> {
        self.send(Cmd::AudioSources(sources))
    }

    /// Where the document's image and video files are (enables media layers in the preview).
    pub fn set_media_paths(&self, paths: HashMap<Id, PathBuf>) -> Result<(), PlayerError> {
        self.send(Cmd::MediaPaths(paths))
    }

    /// The fonts text layers may use (bundled, downloaded and imported).
    pub fn set_fonts(&self, fonts: mz_render::FontStore) -> Result<(), PlayerError> {
        self.send(Cmd::Fonts(fonts))
    }

    /// Applies new preview knobs (device profile, heat or memory pressure changed).
    pub fn set_policy(&self, knobs: Knobs) -> Result<(), PlayerError> {
        self.send(Cmd::Policy(knobs))
    }

    pub fn resize(&self, w: u32, h: u32) -> Result<(), PlayerError> {
        self.send(Cmd::Resize(w, h))
    }

    /// The colour at (x, y) of the next frame. Blocks up to `timeout`.
    pub fn probe(&self, x: u32, y: u32, timeout: Duration) -> Result<[u8; 4], PlayerError> {
        let (tx, rx) = mpsc::channel();
        self.send(Cmd::Probe(x, y, tx))?;
        rx.recv_timeout(timeout).map_err(|_| PlayerError::Stopped)
    }

    pub fn stats(&self) -> PlayerStats {
        self.stats.lock().map(|s| s.clone()).unwrap_or_default()
    }
}

impl Drop for Player {
    fn drop(&mut self) {
        let _ = self.tx.send(Cmd::Quit);
        if let Some(t) = self.thread.take() {
            let _ = t.join();
        }
    }
}

/// The media provider in use: Android decoders when set up, otherwise image files only.
#[cfg(target_os = "android")]
fn provider<'a>(
    android: &'a mut Option<mz_media::android::AndroidMediaProvider>,
    images: &'a mut Box<dyn ImageProvider>,
) -> &'a mut dyn ImageProvider {
    match android {
        Some(p) => p,
        None => images.as_mut(),
    }
}

struct Loop {
    ctx: EglContext,
    renderer: Renderer,
    offscreen: Option<RenderTarget>,
    size: (u32, u32),
    doc: Option<Arc<Document>>,
    playing: bool,
    /// Timeline time at `anchor`.
    base_ms: f64,
    anchor: Instant,
    render_times: FrameTimes,
    intervals: FrameTimes,
    last_present: Option<Instant>,
    frames: u64,
    stats: Arc<Mutex<PlayerStats>>,
    probes: Vec<(u32, u32, Sender<[u8; 4]>)>,
    dirty: bool,
    images: Box<dyn ImageProvider>,
    knobs: Knobs,
    governor: Governor,
    /// Reduced-resolution render target used while the governor scale is below 1.
    work: Option<RenderTarget>,
    scale_changes: u32,
    audio_sources: HashMap<Id, PathBuf>,
    /// The media table last received, to free textures of media that changed or went away.
    media_paths: HashMap<Id, PathBuf>,
    #[cfg(target_os = "android")]
    audio: Option<crate::audio_out::AudioOut>,
    /// Audio devices lost so far, and when to try opening the stream again. Opening blocks
    /// this thread, so a device that keeps dropping its stream is retried a few times with a
    /// pause, then playback carries on without sound instead of stalling on every frame.
    #[cfg(target_os = "android")]
    audio_losses: u32,
    #[cfg(target_os = "android")]
    audio_retry_at: Option<Instant>,
    #[cfg(target_os = "android")]
    android_media: Option<mz_media::android::AndroidMediaProvider>,
    av_offsets: FrameTimes,
    /// Runs expressions each frame (created when first needed; scripts stay on this thread).
    scripts: Option<mz_script::resolve::FrameResolver>,
    expression_errors: Vec<String>,
}

impl Loop {
    fn new(
        output: Output,
        size: (u32, u32),
        stats: Arc<Mutex<PlayerStats>>,
    ) -> Result<Loop, String> {
        let (target, offscreen_size) = match output {
            Output::Window(w) => (
                Target::Window {
                    window: w,
                    recordable: false,
                    ten_bit: false,
                },
                None,
            ),
            Output::Offscreen(w, h) => (Target::Headless, Some((w, h))),
        };
        let ctx = EglContext::new(target).map_err(|e| e.to_string())?;
        ctx.set_swap_interval(1);
        let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.map_err(|e| e.to_string())?;
        let mut renderer = Renderer::new(gpu);
        // A broken layer must not blank the whole preview.
        renderer.keep_going = true;
        let offscreen = match offscreen_size {
            Some((w, h)) => Some(
                renderer
                    .gpu
                    .create_target(w, h, Format::Rgba8)
                    .map_err(|e| e.to_string())?,
            ),
            None => None,
        };
        let size = offscreen_size
            .or_else(|| ctx.surface_size().map(|(w, h)| (w as u32, h as u32)))
            .unwrap_or(size);
        if let Ok(mut s) = stats.lock() {
            let caps = renderer.gpu.caps();
            s.gpu_renderer = caps.renderer.clone();
            s.gpu_max_texture_size = caps.max_texture_size;
            s.gpu_half_float = caps.half_float_targets;
            s.gpu_max_samples = caps.max_samples;
            s.output = size;
        }
        Ok(Loop {
            ctx,
            renderer,
            offscreen,
            size,
            doc: None,
            playing: false,
            base_ms: 0.0,
            anchor: Instant::now(),
            render_times: FrameTimes::default(),
            intervals: FrameTimes::default(),
            last_present: None,
            frames: 0,
            stats,
            probes: Vec::new(),
            dirty: true,
            images: Box::new(NoImages),
            knobs: Knobs::untuned(),
            governor: Governor::new(
                GovernorConfig::for_fps(60.0, Knobs::untuned().min_preview_scale, 1.0),
                1.0,
            ),
            work: None,
            scripts: None,
            expression_errors: Vec::new(),
            scale_changes: 0,
            audio_sources: HashMap::new(),
            media_paths: HashMap::new(),
            #[cfg(target_os = "android")]
            audio: None,
            #[cfg(target_os = "android")]
            audio_losses: 0,
            #[cfg(target_os = "android")]
            audio_retry_at: None,
            #[cfg(target_os = "android")]
            android_media: None,
            av_offsets: FrameTimes::default(),
        })
    }

    /// Makes the playhead's current time the new base. Audio restarts from `base_ms`, and while
    /// playing the clock comes from that audio, so restarting without this rewound playback to
    /// the last play or seek on every edit.
    fn rebase(&mut self) {
        if self.playing {
            self.base_ms = self.now_ms();
            self.anchor = Instant::now();
        }
    }

    /// Whether the playhead follows a running audio stream.
    fn audio_clock(&self) -> bool {
        #[cfg(target_os = "android")]
        if self.playing && self.audio.is_some() {
            return true;
        }
        false
    }

    fn now_ms(&self) -> f64 {
        #[cfg(target_os = "android")]
        if let (true, Some(a)) = (self.playing, &self.audio) {
            return a.now_ms();
        }
        if self.playing {
            self.base_ms + self.anchor.elapsed().as_secs_f64() * 1000.0
        } else {
            self.base_ms
        }
    }

    fn run(&mut self, rx: Receiver<Cmd>) {
        loop {
            // While idle, block for commands; while playing, drain them and keep rendering.
            let wait = if self.playing || self.dirty || !self.probes.is_empty() {
                Duration::ZERO
            } else {
                Duration::from_millis(250)
            };
            match rx.recv_timeout(wait) {
                Ok(cmd) => {
                    if !self.handle(cmd) {
                        return;
                    }
                    while let Ok(cmd) = rx.try_recv() {
                        if !self.handle(cmd) {
                            return;
                        }
                    }
                }
                Err(RecvTimeoutError::Timeout) => {}
                Err(RecvTimeoutError::Disconnected) => return,
            }
            if self.doc.is_some() && (self.playing || self.dirty || !self.probes.is_empty()) {
                self.frame();
            }
        }
    }

    fn handle(&mut self, cmd: Cmd) -> bool {
        match cmd {
            Cmd::Document(d) => {
                if let Ok(mut s) = self.stats.lock() {
                    s.document_elements = d.root.elements.len() as u32;
                    s.document_revision = d.header.revision;
                }
                self.doc = Some(d);
                self.dirty = true;
                self.rebase();
                self.restart_audio();
            }
            Cmd::Play => {
                if !self.playing {
                    self.anchor = Instant::now();
                    self.playing = true;
                    self.restart_audio();
                }
            }
            Cmd::Pause => {
                // The audio clock keeps counting through loops; the playhead is inside the project.
                let duration = self.doc.as_ref().map_or(1, |d| d.root.duration.max(1)) as f64;
                self.base_ms = self.now_ms() % duration;
                self.playing = false;
                self.dirty = true;
                self.stop_audio();
            }
            Cmd::Seek(ms) => {
                self.base_ms = ms.max(0.0);
                self.anchor = Instant::now();
                self.dirty = true;
                self.restart_audio();
            }
            Cmd::MediaPaths(paths) => {
                self.set_media_provider(paths);
                self.dirty = true;
            }
            Cmd::AudioSources(src) => {
                self.audio_sources = src;
                self.rebase();
                self.restart_audio();
            }
            Cmd::Resize(w, h) => {
                self.size = (w.max(1), h.max(1));
                if let Some(t) = self.offscreen.take() {
                    self.renderer.gpu.delete_target(t);
                    self.offscreen = self
                        .renderer
                        .gpu
                        .create_target(self.size.0, self.size.1, Format::Rgba8)
                        .ok();
                }
                self.dirty = true;
            }
            Cmd::Policy(k) => {
                self.knobs = k;
                self.renderer.invalidate_groups();
                self.renderer.set_msaa(k.msaa_samples);
                self.renderer.effect_lod = k.effect_lod;
                let fps = self.fps_cap();
                if self
                    .governor
                    .reconfigure(GovernorConfig::for_fps(
                        fps,
                        k.min_preview_scale,
                        k.preview_scale,
                    ))
                    .is_some()
                {
                    self.scale_changes += 1;
                }
                self.dirty = true;
            }
            Cmd::Fonts(f) => {
                self.renderer.fonts = f;
                self.renderer.invalidate_groups();
                self.dirty = true;
            }
            Cmd::Probe(x, y, tx) => self.probes.push((x, y, tx)),
            Cmd::Quit => return false,
        }
        true
    }

    fn frame(&mut self) {
        let Some(doc) = self.doc.clone() else { return };
        // A disconnected audio device stops the stream for good: reopen it on the new route.
        #[cfg(target_os = "android")]
        if self.audio.as_ref().is_some_and(|a| a.lost()) {
            self.base_ms = self.audio.as_ref().map_or(self.base_ms, |a| a.now_ms());
            self.anchor = Instant::now();
            self.stop_audio();
            self.audio_losses += 1;
            self.audio_retry_at = (self.audio_losses <= MAX_AUDIO_LOSSES).then(|| {
                Instant::now() + Duration::from_millis(500 * u64::from(self.audio_losses))
            });
            if let Ok(mut s) = self.stats.lock() {
                s.last_error = Some(format!("audio: device lost ({}×)", self.audio_losses));
            }
        }
        #[cfg(target_os = "android")]
        if self.audio_retry_at.is_some_and(|at| Instant::now() >= at) {
            self.audio_retry_at = None;
            self.restart_audio();
        }
        let duration = doc.root.duration.max(1) as f64;
        let mut t = self.now_ms();
        if t >= duration {
            if self.playing {
                // Loop playback. A running audio stream loops by itself (its clock keeps
                // counting), so only the wall clock is wound back.
                t %= duration;
                if !self.audio_clock() {
                    self.base_ms = t;
                    self.anchor = Instant::now();
                }
            } else {
                // Paused at or past the end: show the last frame, not the first.
                t = (duration - 1.0).max(0.0);
                self.base_ms = t;
            }
        }
        if let Some((w, h)) = self.ctx.surface_size() {
            self.size = (w as u32, h as u32);
        }
        let started = Instant::now();
        // Playing: the governor's scale, capped by the effect LOD while a heavy effect is in
        // the frame. Paused: full resolution ("refine on idle").
        let scale = if self.playing {
            let s = self.governor.scale();
            if self.knobs.effect_lod < 1.0 && has_heavy_effect(&doc, t) {
                s.min(self.knobs.effect_lod.max(0.33))
            } else {
                s
            }
        } else {
            1.0
        };
        let result = self
            .render_scaled(&doc, t, scale)
            .and_then(|_| self.renderer.take_layer_error().map_or(Ok(()), Err));
        if let Err(e) = &result {
            if let Ok(mut s) = self.stats.lock() {
                s.last_error = Some(e.clone());
            }
        }
        self.answer_probes();
        let _ = self.ctx.swap();
        if self.offscreen.is_some() {
            self.renderer.gpu.finish();
        }
        let work_ms = started.elapsed().as_secs_f32() * 1000.0;
        #[cfg(target_os = "android")]
        if let (true, Some(a)) = (self.playing, &self.audio) {
            self.av_offsets
                .push(loop_offset_ms(t, a.now_ms(), duration) as f32);
        }
        if self.playing && self.governor.frame(work_ms).is_some() {
            self.scale_changes += 1;
        }
        // Swap does not block on every surface (offscreen, Flutter's texture producers), so pace to
        // the scene frame rate, capped at 60: drawing more frames than the scene has wastes battery.
        if self.playing {
            // At least 10 fps, so commands (pause, quit) never wait more than 100 ms even in
            // very slow scenes.
            let fps = doc
                .root
                .frame_rate
                .as_f64()
                .min(self.fps_cap() as f64)
                .max(10.0);
            let frame = Duration::from_secs_f64(1.0 / fps);
            let due = self.last_present.map(|p| p + frame).unwrap_or(started);
            if let Some(rest) = due.checked_duration_since(Instant::now()) {
                std::thread::sleep(rest);
            }
        }
        let now = Instant::now();
        self.render_times
            .push((now - started).as_secs_f32() * 1000.0);
        if let Some(prev) = self.last_present {
            self.intervals.push((now - prev).as_secs_f32() * 1000.0);
        }
        self.last_present = Some(now);
        self.frames += 1;
        self.dirty = false;
        if let Ok(mut s) = self.stats.lock() {
            s.frames_rendered = self.frames;
            s.playing = self.playing;
            s.expression_errors.clone_from(&self.expression_errors);
            s.time_ms = t;
            s.render_ms_mean = self.render_times.mean();
            s.render_ms_p95 = self.render_times.percentile(95.0);
            s.interval_ms_mean = self.intervals.mean();
            s.interval_ms_p95 = self.intervals.percentile(95.0);
            s.output = self.size;
            s.preview_scale = scale;
            s.scale_changes = self.scale_changes;
            s.av_offset_ms_mean = self.av_offsets.mean();
            s.av_offset_ms_p95 = self.av_offsets.percentile(95.0);
            #[cfg(target_os = "android")]
            {
                s.audio_active = self.audio.is_some();
                s.audio_underruns = self.audio.as_ref().map_or(0, |a| a.underruns());
                s.audio_clock = self
                    .audio
                    .as_ref()
                    .map_or("", |a| a.clock_source())
                    .to_string();
            }
        }
    }

    fn set_media_provider(&mut self, paths: HashMap<Id, PathBuf>) {
        // Uploaded stills of media that changed or went away would otherwise stay in GPU
        // memory for as long as the preview lives.
        let stale = mz_media::paths::stale(&self.media_paths, &paths);
        self.renderer.evict_images(|id| !stale.contains(id));
        self.media_paths = paths.clone();
        #[cfg(target_os = "android")]
        {
            if let Some(media) = self.android_media.as_mut() {
                media.set_paths(&self.renderer.gpu, paths);
                return;
            }
            match mz_gpu::android_image::HardwareBufferImporter::new(&self.ctx) {
                Ok(importer) => {
                    let max = self.renderer.gpu.caps().max_texture_size;
                    let mut media =
                        mz_media::android::AndroidMediaProvider::new(importer, paths, max);
                    media.set_stall(PREVIEW_DECODE_STALL);
                    self.android_media = Some(media);
                    return;
                }
                Err(e) => {
                    if let Ok(mut s) = self.stats.lock() {
                        s.last_error = Some(format!("media import: {e}"));
                    }
                }
            }
            return;
        }
        #[allow(unreachable_code)]
        {
            let max = self.renderer.gpu.caps().max_texture_size;
            self.images = Box::new(mz_media::images::FileImages::new(paths, max));
        }
    }

    /// (Re)starts audio at the playhead when playing a document that has audio sources.
    fn restart_audio(&mut self) {
        self.stop_audio();
        #[cfg(target_os = "android")]
        if self.playing && !self.audio_sources.is_empty() {
            if let Some(doc) = &self.doc {
                if mz_audio::mixer::has_audio(doc) {
                    let at = self.base_ms;
                    let opened = Instant::now();
                    let started =
                        crate::audio_out::AudioOut::start(doc.clone(), &self.audio_sources, at);
                    if let Ok(mut s) = self.stats.lock() {
                        s.audio_opens += 1;
                        let ms = opened.elapsed().as_secs_f64() * 1000.0;
                        s.audio_open_ms_max = s.audio_open_ms_max.max(ms);
                    }
                    match started {
                        Ok(a) => self.audio = Some(a),
                        Err(e) => {
                            if let Ok(mut s) = self.stats.lock() {
                                s.last_error = Some(format!("audio: {e}"));
                            }
                        }
                    }
                }
            }
        }
    }

    fn stop_audio(&mut self) {
        #[cfg(target_os = "android")]
        {
            self.audio = None;
        }
    }

    fn fps_cap(&self) -> f32 {
        let scene = self
            .doc
            .as_ref()
            .map_or(60.0, |d| d.root.frame_rate.as_f64() as f32);
        scene.min(self.knobs.preview_fps_cap).max(1.0)
    }

    /// Renders at `scale` of the output size, upscaling into the output when below 1.
    fn render_scaled(&mut self, doc: &Document, t: f64, scale: f32) -> Result<(), String> {
        // Expressions become plain values for this frame.
        if self.scripts.is_none() {
            self.scripts = mz_script::resolve::FrameResolver::new(Default::default()).ok();
        }
        let resolved = self.scripts.as_mut().map(|r| r.resolve(doc, t));
        self.expression_errors = resolved
            .as_ref()
            .map(|r| {
                r.errors
                    .iter()
                    .map(|(id, m)| format!("{id}: {m}"))
                    .collect()
            })
            .unwrap_or_default();
        let doc = match &resolved {
            Some(mz_script::resolve::Resolved {
                document: Some(d), ..
            }) => d,
            _ => doc,
        };
        let (fw, fh) = self.size;
        let full = scale >= 0.999;
        if full {
            let req = RenderRequest {
                document: doc,
                scene: &doc.root,
                time: t,
                output: (fw, fh),
            };
            return self
                .renderer
                .render(&req, self.offscreen.as_ref(), {
                    #[cfg(target_os = "android")]
                    {
                        provider(&mut self.android_media, &mut self.images)
                    }
                    #[cfg(not(target_os = "android"))]
                    {
                        self.images.as_mut()
                    }
                })
                .map(|_| ())
                .map_err(|e| e.to_string());
        }
        let (rw, rh) = (
            ((fw as f32 * scale).round() as u32).max(1),
            ((fh as f32 * scale).round() as u32).max(1),
        );
        if self
            .work
            .as_ref()
            .is_none_or(|w| (w.width(), w.height()) != (rw, rh))
        {
            if let Some(old) = self.work.take() {
                self.renderer.gpu.delete_target(old);
            }
            self.work = Some(
                self.renderer
                    .gpu
                    .create_target(rw, rh, Format::Rgba8)
                    .map_err(|e| e.to_string())?,
            );
        }
        let work = self.work.as_ref().unwrap();
        let req = RenderRequest {
            document: doc,
            scene: &doc.root,
            time: t,
            output: (rw, rh),
        };
        self.renderer
            .render(&req, Some(work), {
                #[cfg(target_os = "android")]
                {
                    provider(&mut self.android_media, &mut self.images)
                }
                #[cfg(not(target_os = "android"))]
                {
                    self.images.as_mut()
                }
            })
            .map_err(|e| e.to_string())?;
        let gpu = &mut self.renderer.gpu;
        gpu.bind_target(self.offscreen.as_ref(), (fw, fh));
        gpu.clear([0.0; 4]);
        gpu.draw_quad(mz_gpu::QuadDraw {
            texture: &work.texture,
            transform: [fw as f32, 0.0, 0.0, fh as f32, 0.0, 0.0],
            tint: [1.0; 4],
            blend: mz_gpu::BlendState::Replace,
        });
        Ok(())
    }

    fn answer_probes(&mut self) {
        for (x, y, tx) in self.probes.drain(..) {
            let _ = tx.send(self.renderer.gpu.read_pixel(x, y));
        }
    }
}

/// How far the frame at `t` is from the audio heard at `heard`, both within a loop of
/// `duration` ms. A looping audio stream's clock keeps counting through every loop while `t`
/// wraps, so the distance is taken around the loop.
#[cfg_attr(not(target_os = "android"), allow(dead_code))]
fn loop_offset_ms(t: f64, heard: f64, duration: f64) -> f64 {
    let d = (t - heard).rem_euclid(duration);
    d.min(duration - d)
}

/// Whether a layer on screen at `t` (ms) carries an effect measured as heavy.
fn has_heavy_effect(doc: &Document, t: f64) -> bool {
    let mut heavy = false;
    doc.root.walk(&mut |e, depth| {
        // Nested layers run on their group's clock; any heavy one counts.
        let on = depth > 0 || (e.span.start as f64 <= t && t < e.span.end as f64);
        heavy |= on
            && e.effects.iter().any(|fx| {
                fx.enabled && mz_effects::cost::tier(&fx.effect) == mz_effects::cost::Tier::Heavy
            });
    });
    heavy
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_model::fixtures::sample_document;

    #[test]
    fn heavy_effects_are_found_only_while_on_screen() {
        let mut doc = sample_document();
        assert!(!has_heavy_effect(&doc, 0.0));
        let def = mz_effects::registry()
            .get("com.alightcreative.effects.3d_point_cloud")
            .unwrap();
        let e = std::sync::Arc::make_mut(&mut doc.root.elements[0]);
        e.effects.push(mz_effects::default_instance(def));
        let span = e.span;
        assert!(has_heavy_effect(&doc, span.start as f64));
        assert!(!has_heavy_effect(&doc, span.end as f64 + 1.0));
    }

    #[test]
    fn offscreen_loop_renders_and_reports() {
        let p = Player::spawn(Output::Offscreen(64, 36), (64, 36)).unwrap();
        let mut doc = sample_document();
        doc.root.frame_rate = mz_time::FrameRate::FPS_60;
        p.set_document(Arc::new(doc)).unwrap();
        p.play().unwrap();
        std::thread::sleep(Duration::from_millis(400));
        // The portrait fixture is letterboxed into the landscape output: bars are transparent,
        // the centre shows the opaque scene.
        assert_eq!(p.probe(1, 1, Duration::from_secs(2)).unwrap()[3], 0);
        assert_eq!(p.probe(32, 18, Duration::from_secs(2)).unwrap()[3], 255);
        let s = p.stats();
        assert!(s.frames_rendered >= 5, "{s:?}");
        assert!(s.playing);
        assert!(
            s.interval_ms_mean > 10.0 && s.interval_ms_mean < 40.0,
            "{s:?}"
        );
        assert!(s.gpu_renderer.contains("llvmpipe") || !s.gpu_renderer.is_empty());
        assert_eq!(
            s.preview_scale, 1.0,
            "a cheap scene stays at full resolution"
        );
        p.pause().unwrap();
        p.seek(1500.0).unwrap();
        std::thread::sleep(Duration::from_millis(100));
        assert!((p.stats().time_ms - 1500.0).abs() < 1.0);
    }

    #[test]
    fn a_paused_seek_past_the_end_shows_the_last_frame() {
        let p = Player::spawn(Output::Offscreen(64, 36), (64, 36)).unwrap();
        let doc = sample_document();
        let end = doc.root.duration as f64;
        p.set_document(Arc::new(doc)).unwrap();
        p.seek(end + 500.0).unwrap();
        // Under a loaded test run the render thread can take longer than one short sleep.
        let deadline = std::time::Instant::now() + Duration::from_secs(3);
        while p.stats().time_ms != end - 1.0 && std::time::Instant::now() < deadline {
            std::thread::sleep(Duration::from_millis(20));
        }
        assert_eq!(p.stats().time_ms, end - 1.0);
    }

    #[test]
    fn edits_while_playing_keep_the_playhead() {
        let p = Player::spawn(Output::Offscreen(64, 36), (64, 36)).unwrap();
        let doc = Arc::new(sample_document());
        p.set_document(doc.clone()).unwrap();
        p.play().unwrap();
        std::thread::sleep(Duration::from_millis(500));
        let before = p.stats().time_ms;
        assert!(before > 200.0, "{before}");
        p.set_document(doc).unwrap();
        std::thread::sleep(Duration::from_millis(100));
        assert!(
            p.stats().time_ms >= before,
            "an edit must not rewind playback"
        );
    }

    #[test]
    fn policy_caps_preview_scale_and_paused_frames_refine_to_full() {
        let p = Player::spawn(Output::Offscreen(64, 36), (64, 36)).unwrap();
        let mut doc = sample_document();
        doc.root.frame_rate = mz_time::FrameRate::FPS_30;
        p.set_document(Arc::new(doc)).unwrap();
        let mut k = Knobs::untuned();
        k.preview_scale = 0.5;
        p.set_policy(k).unwrap();
        p.play().unwrap();
        // Stats are published from the render loop, which a loaded host can take well over a
        // fixed sleep to reach: wait for them instead.
        let wait_for = |scale: f32| {
            let deadline = std::time::Instant::now() + Duration::from_secs(5);
            while p.stats().preview_scale != scale && std::time::Instant::now() < deadline {
                std::thread::sleep(Duration::from_millis(10));
            }
            p.stats()
        };
        let s = wait_for(0.5);
        assert_eq!(s.preview_scale, 0.5, "{s:?}");
        assert!(s.scale_changes >= 1);
        // Upscaled output still fills the frame.
        assert_eq!(p.probe(32, 18, Duration::from_secs(2)).unwrap()[3], 255);
        p.pause().unwrap();
        assert_eq!(wait_for(1.0).preview_scale, 1.0);
    }

    #[test]
    fn audio_video_offset_is_measured_within_the_loop() {
        use super::loop_offset_ms;
        // Third loop of a 1 s clip: the audio clock reads 3004 ms, the frame is at 2 ms.
        assert!((loop_offset_ms(2.0, 3004.0, 1000.0) - 2.0).abs() < 1e-9);
        // Video slightly ahead across the loop point.
        assert!((loop_offset_ms(1.0, 999.0, 1000.0) - 2.0).abs() < 1e-9);
        assert!((loop_offset_ms(500.0, 480.0, 1000.0) - 20.0).abs() < 1e-9);
    }
}
