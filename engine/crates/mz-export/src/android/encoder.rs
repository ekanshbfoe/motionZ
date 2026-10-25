use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use mz_audio::mixer::{has_audio, Mixer};
use mz_audio::pcmfile::PcmFile;
use mz_audio::source::PcmFileProvider;
use mz_audio::{CHANNELS, RATE};
use mz_gpu::android_image::HardwareBufferImporter;
use mz_gpu::egl::{EglContext, Target};
use mz_gpu::Gpu;
use mz_media::android::ndkmedia::{
    Codec, Output, BUFFER_FLAG_CODEC_CONFIG, BUFFER_FLAG_END_OF_STREAM,
};
use mz_media::android::AndroidMediaProvider;
use mz_model::{Document, Id};
use mz_render::{RenderRequest, Renderer};
use ndk::media::media_format::MediaFormat;

use super::mux::{Kind, Mux};
use crate::format::{AudioFormat, Container, ExportFormat};
use crate::plan::ExportSettings;
use crate::report::{self, Stage};

const COLOR_FORMAT_SURFACE: i32 = 0x7F00_0789;
const HEVC_MAIN10: i32 = 2;
const AAC_LC: i32 = 2;
/// AAC consumes 1024 frames per access unit; feed exactly that much per input buffer.
const AUDIO_CHUNK: usize = 1024;
/// Samples of encoder plus decoder delay ("priming") of Android's AAC-LC encoders, measured on
/// devices: decoded audio is the input delayed by this much. Export drops the access units that
/// hold the priming and shifts the rest back, so decoded audio lines up with video (MediaMuxer
/// cannot write the edit list that would otherwise tell players to skip it).
const AAC_PRIMING: i64 = 2048;
/// Keep audio this far ahead of video so the muxer interleaves tightly.
const AUDIO_LEAD_US: i64 = 200_000;

use crate::{err, ExportError};

#[derive(Clone, Debug, Default)]
pub struct ExportReport {
    pub frames: u32,
    pub audio_frames: u64,
    pub encoder: String,
    pub elapsed_ms: u64,
    pub bytes: u64,
    pub width: u32,
    pub height: u32,
    pub bitrate: u32,
    pub media_errors: Vec<String>,
}

/// Where the export finds its media: video files and decoded-audio caches, by media id.
#[derive(Clone, Debug, Default)]
pub struct MediaFiles {
    pub video: HashMap<Id, PathBuf>,
    pub audio_pcm: HashMap<Id, PathBuf>,
    /// Fonts for text layers; `None` uses the bundled ones.
    pub fonts: Option<mz_render::FontStore>,
}

pub(super) fn drain(
    codec: &Codec,
    kind: Kind,
    mux: &mut Mux,
    wait: Duration,
) -> Result<(), ExportError> {
    loop {
        match codec.dequeue_output(wait).map_err(err("dequeue output"))? {
            Output::TryAgain => return Ok(()),
            Output::BuffersChanged => {}
            Output::FormatChanged => {
                let f = codec
                    .output_format()
                    .ok_or_else(|| ExportError("no output format".into()))?;
                mux.add(kind, &f)?;
            }
            Output::Buffer(info) => {
                if info.flags & BUFFER_FLAG_CODEC_CONFIG == 0 && info.size > 0 {
                    if kind == Kind::Audio && mux.audio_skip > 0 {
                        mux.audio_skip -= 1;
                    } else {
                        let pts = match kind {
                            Kind::Audio => info.pts_us - mux.audio_shift_us,
                            Kind::Video => info.pts_us,
                        };
                        mux.write(kind, codec.output_buffer(&info), pts, info.flags)?;
                    }
                }
                codec.release_output(info.index, false);
                if info.flags & BUFFER_FLAG_END_OF_STREAM != 0 {
                    mux.eos[kind as usize] = true;
                    return Ok(());
                }
            }
        }
    }
}

/// Mixes and feeds audio to the AAC encoder up to `until_us`, then end-of-stream when done.
pub(super) struct AudioFeed {
    pub(super) codec: Codec,
    mixer: Mixer,
    sources: PcmFileProvider,
    pub(super) fed: i64,
    total: i64,
    start_frame: i64,
    eos_sent: bool,
    buf: Vec<f32>,
}

impl AudioFeed {
    /// Encoder input time of the next frame.
    fn input_us(&self) -> i64 {
        self.fed * 1_000_000 / RATE as i64
    }

    pub(super) fn feed(&mut self, doc: &Document, until_us: i64) -> Result<(), ExportError> {
        while !self.eos_sent && self.input_us() <= until_us {
            let Some(idx) = self.codec.dequeue_input(Duration::from_millis(2)) else {
                return Ok(());
            };
            if self.fed >= self.total {
                self.codec
                    .queue_input(idx, 0, self.input_us(), BUFFER_FLAG_END_OF_STREAM)
                    .map_err(err("audio eos"))?;
                self.eos_sent = true;
                return Ok(());
            }
            let n = (AUDIO_CHUNK as i64).min(self.total - self.fed) as usize;
            self.buf.resize(n * CHANNELS, 0.0);
            let mut buf = std::mem::take(&mut self.buf);
            self.mixer.render(
                doc,
                self.start_frame + self.fed,
                &mut buf,
                &mut self.sources,
            );
            let input = self.codec.input_buffer(idx);
            let bytes = n * CHANNELS * 2;
            if input.len() < bytes {
                return Err(ExportError(format!(
                    "audio input buffer too small ({} < {bytes})",
                    input.len()
                )));
            }
            for (i, s) in buf.iter().enumerate() {
                let v = (s.clamp(-1.0, 1.0) * 32767.0).round() as i16;
                input[i * 2..i * 2 + 2].copy_from_slice(&v.to_le_bytes());
            }
            self.buf = buf;
            let pts = self.input_us();
            self.codec
                .queue_input(idx, bytes, pts, 0)
                .map_err(err("audio input"))?;
            self.fed += n as i64;
        }
        Ok(())
    }
}

/// An AAC-LC or Opus encoder at the mixer's rate and channel count.
fn audio_encoder(mime: &str, bitrate: u32) -> Result<Codec, ExportError> {
    let mut f = MediaFormat::new();
    f.set_str("mime", mime);
    f.set_i32("sample-rate", RATE as i32);
    f.set_i32("channel-count", CHANNELS as i32);
    f.set_i32("bitrate", bitrate as i32);
    if mime == AAC {
        f.set_i32("aac-profile", AAC_LC);
    }
    f.set_i32("max-input-size", (AUDIO_CHUNK * CHANNELS * 2) as i32);
    let mut c = Codec::encoder(mime).map_err(err("audio encoder"))?;
    c.configure(&f, None, true)
        .map_err(err("configure audio"))?;
    c.start().map_err(err("start audio"))?;
    Ok(c)
}

const AAC: &str = "audio/mp4a-latm";
pub(super) const OPUS: &str = "audio/opus";

/// One encoded audio frame: 1024 samples for AAC, 20 ms for Opus.
fn audio_frame_us(mime: &str) -> i64 {
    if mime == OPUS {
        20_000
    } else {
        AUDIO_CHUNK as i64 * 1_000_000 / RATE as i64
    }
}

pub(super) fn audio_feed(
    settings: &ExportSettings,
    media: &MediaFiles,
    mime: &str,
) -> Result<AudioFeed, ExportError> {
    let mut sources = PcmFileProvider::default();
    for (id, path) in &media.audio_pcm {
        sources
            .files
            .insert(*id, PcmFile::open(path).map_err(err("open audio cache"))?);
    }
    Ok(AudioFeed {
        codec: audio_encoder(mime, settings.audio_bitrate)?,
        mixer: Mixer::new(),
        sources,
        fed: 0,
        total: settings.audio_frames(RATE),
        start_frame: settings.start * RATE as i64 / 1000,
        eos_sent: false,
        buf: Vec::new(),
    })
}

/// Audio only, as AAC in an `.m4a`. `key` names the journal (see [`export_video`]).
pub fn export_aac(
    doc: &Document,
    settings: &ExportSettings,
    out: &Path,
    media: MediaFiles,
    key: u64,
    mut progress: impl FnMut(u32, u32) -> bool,
) -> Result<ExportReport, ExportError> {
    if settings.format != ExportFormat::Audio(AudioFormat::Aac) {
        return Err(ExportError("not an AAC export".into()));
    }
    let started = Instant::now();
    let mut a = audio_feed(settings, &media, AAC)?;
    let mut mux = Mux::new(
        Container::Mp4,
        out,
        [false, true],
        [0, audio_frame_us(AAC)],
        ["", AAC],
        key,
        None,
    )?;
    mux.audio_skip = (AAC_PRIMING / AUDIO_CHUNK as i64) as u32;
    mux.audio_shift_us = AAC_PRIMING * 1_000_000 / RATE as i64;
    let deadline = Instant::now() + Duration::from_secs(600);
    let step_us = 100_000;
    let mut until = 0i64;
    report::stage(Stage::Audio);
    while !mux.eos[1] {
        if Instant::now() > deadline {
            return Err(ExportError("audio encoder did not finish".into()));
        }
        until += step_us;
        a.feed(doc, until)?;
        drain(&a.codec, Kind::Audio, &mut mux, Duration::from_millis(2))?;
        let done = (a.fed * 1000 / a.total.max(1)) as u32;
        if !progress(done.min(1000), 1000) {
            return Err(ExportError("cancelled".into()));
        }
    }
    report::stage(Stage::Package);
    mux.finish()?;
    report::verify_container(out, Container::Mp4)?;
    Ok(ExportReport {
        frames: 0,
        audio_frames: a.fed as u64,
        encoder: a.codec.name(),
        elapsed_ms: started.elapsed().as_millis() as u64,
        bytes: std::fs::metadata(out).map(|m| m.len()).unwrap_or(0),
        width: 0,
        height: 0,
        bitrate: settings.audio_bitrate,
        media_errors: Vec::new(),
    })
}

/// Renders `doc` over `settings` into a video at `out` (any container and codec of
/// [`ExportFormat::Video`]), with a sound track when the project has audio and decoded caches
/// are given: AAC, or Opus in WebM. `progress(done, total)` after each frame; false cancels.
///
/// Samples go to a journal next to `out` first. When a journal for the same `key` (the caller's
/// hash of the document and settings) is already there, the export resumes from its last
/// complete key frame instead of starting over.
pub fn export_video(
    doc: &Document,
    settings: &ExportSettings,
    out: &Path,
    media: MediaFiles,
    key: u64,
    mut progress: impl FnMut(u32, u32) -> bool,
) -> Result<ExportReport, ExportError> {
    settings.format.validate().map_err(ExportError)?;
    let container = match settings.format {
        ExportFormat::Video { container, .. } => container,
        _ => return Err(ExportError("not a video format".into())),
    };
    let started = Instant::now();
    let (w, h) = settings.encoded_size();
    let mut format = MediaFormat::new();
    format.set_str("mime", settings.codec().mime());
    format.set_i32("width", w as i32);
    format.set_i32("height", h as i32);
    format.set_i32("bitrate", settings.bitrate() as i32);
    format.set_f32("frame-rate", settings.frame_rate.as_f64() as f32);
    format.set_f32("i-frame-interval", settings.key_frame_interval);
    format.set_i32("color-format", COLOR_FORMAT_SURFACE);
    let ten_bit = matches!(settings.format, ExportFormat::Video { ten_bit: true, .. });
    if ten_bit {
        // HEVC Main10, BT.709 SDR: the 8-bit composite without encoder banding (ADR-0017).
        format.set_i32("profile", HEVC_MAIN10);
        format.set_i32("color-standard", 1);
        format.set_i32("color-range", 2);
        format.set_i32("color-transfer", 3);
    }
    // MOV and Matroska are written without composition offsets.
    format.set_i32("max-bframes", 0);

    let mut codec = match &settings.encoder {
        Some(name) => Codec::by_name(name).map_err(err("encoder"))?,
        None => Codec::encoder(settings.codec().mime()).map_err(err("encoder"))?,
    };
    codec
        .configure(&format, None, true)
        .map_err(err("configure encoder"))?;
    let surface = codec.create_input_surface().map_err(err("input surface"))?;
    codec.start().map_err(err("start encoder"))?;

    let mut media_errors = Vec::new();
    let resume = crate::journal::read(&crate::journal::journal_path(out), key)?
        .as_deref()
        .and_then(crate::journal::resume_point);
    let first_frame = resume.map_or(0, |r| {
        settings
            .frames()
            .position(|j| j.pts_ns / 1000 >= r.video_pts_us)
            .unwrap_or(0)
    });
    let audio_mime = if container == Container::Webm {
        OPUS
    } else {
        AAC
    };
    let mut audio = if has_audio(doc) && !media.audio_pcm.is_empty() {
        match audio_feed(settings, &media, audio_mime) {
            Ok(a) => Some(a),
            // WebM needs Opus (Android 10+); without it the video is still worth having.
            Err(e) if audio_mime == OPUS => {
                media_errors.push(format!("no Opus encoder, exported without sound: {e}"));
                None
            }
            Err(e) => return Err(e),
        }
    } else {
        None
    };
    let mut mux = Mux::new(
        container,
        out,
        [true, audio.is_some()],
        [
            (1e6 / settings.frame_rate.as_f64()).round() as i64,
            audio_frame_us(audio_mime),
        ],
        [settings.codec().mime(), audio_mime],
        key,
        resume,
    )?;
    if audio_mime == AAC {
        mux.audio_skip = (AAC_PRIMING / AUDIO_CHUNK as i64) as u32;
        mux.audio_shift_us = AAC_PRIMING * 1_000_000 / RATE as i64;
    }

    let ctx = EglContext::new(Target::Window {
        window: surface.ptr().as_ptr().cast(),
        recordable: true,
        ten_bit,
    })
    .map_err(err("EGL"))?;
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.map_err(err("GPU"))?;
    let importer = HardwareBufferImporter::new(&ctx).map_err(err("hardware buffer import"))?;
    let max = gpu.caps().max_texture_size;
    let mut provider = AndroidMediaProvider::new(importer, media.video, max);
    let mut renderer = Renderer::new(gpu);
    if let Some(f) = media.fonts {
        renderer.fonts = f;
    }
    let total = settings.frame_count() as u32;
    if let (Some(a), Some(p)) = (audio.as_mut(), resume.and_then(|r| r.last_audio_pts_us)) {
        // Audio runs ahead: continue after the last frame the journal kept.
        let next = p + audio_frame_us(audio_mime);
        a.fed = (next as i128 * RATE as i128 / 1_000_000) as i64;
    }
    let mut frames = first_frame as u32;
    let mut scripts = crate::scripts::resolver();
    // The first frame out of the encoder is always a sync frame; later ones are asked for when
    // the encoder does not flag its own (see `ExportSettings::sync_frame_overdue`).
    let mut asked_us = settings.frames().nth(first_frame).map(|j| j.pts_ns / 1000);
    report::stage(Stage::Render);
    for job in settings.frames().skip(first_frame) {
        let pts_us = job.pts_ns / 1000;
        let last_key = mux.last_key_us.max(asked_us).unwrap_or(pts_us);
        if settings.sync_frame_overdue(last_key, pts_us) {
            // Best effort: an encoder that refuses still exports, it just resumes from further back.
            let _ = codec.request_sync_frame();
            asked_us = Some(pts_us);
        }
        let frame_doc = crate::scripts::frame(&mut scripts, doc, job.time);
        let req = RenderRequest {
            document: &frame_doc,
            scene: &frame_doc.root,
            time: job.time,
            output: (w, h),
        };
        renderer
            .render(&req, None, &mut provider)
            .map_err(err("render"))?;
        ctx.set_presentation_time_ns(job.pts_ns);
        ctx.swap().map_err(err("swap"))?;
        frames += 1;
        if let Some(max_h) = report::preview_due() {
            // A separate small render: the encoder's surface is never read back.
            let (pw, ph) = report::fit(w, h, max_h);
            let small = RenderRequest {
                document: &frame_doc,
                scene: &frame_doc.root,
                time: job.time,
                output: (pw, ph),
            };
            if let Ok(px) = renderer.render_to_rgba8(&small, &mut provider) {
                report::preview(frames, pw, ph, px);
            }
        }
        drain(&codec, Kind::Video, &mut mux, Duration::ZERO)?;
        if let Some(a) = audio.as_mut() {
            a.feed(doc, job.pts_ns / 1000 + AUDIO_LEAD_US)?;
            drain(&a.codec, Kind::Audio, &mut mux, Duration::ZERO)?;
        }
        if !progress(frames, total) {
            provider.release(&renderer.gpu);
            return Err(ExportError("cancelled".into()));
        }
    }
    report::stage(Stage::Encode);
    codec
        .signal_end_of_input_stream()
        .map_err(err("end of stream"))?;
    let deadline = Instant::now() + Duration::from_secs(30);
    while !(mux.eos[0] && mux.eos[1]) {
        report::check_cancel()?;
        if Instant::now() > deadline {
            return Err(ExportError("encoders did not finish".into()));
        }
        if mux.eos[0] {
            report::stage(Stage::Audio);
        }
        if let Some(a) = audio.as_mut() {
            a.feed(doc, i64::MAX)?;
            drain(&a.codec, Kind::Audio, &mut mux, Duration::from_millis(2))?;
        }
        drain(&codec, Kind::Video, &mut mux, Duration::from_millis(5))?;
    }
    provider.release(&renderer.gpu);
    media_errors.append(&mut provider.errors);
    report::stage(Stage::Package);
    mux.finish()?;
    report::verify_container(out, container)?;
    let encoder = codec.name();
    let audio_frames = audio.as_ref().map_or(0, |a| a.fed as u64);
    drop(renderer);
    drop(ctx);
    drop(codec);
    Ok(ExportReport {
        frames,
        audio_frames,
        encoder,
        elapsed_ms: started.elapsed().as_millis() as u64,
        bytes: std::fs::metadata(out).map(|m| m.len()).unwrap_or(0),
        width: w,
        height: h,
        bitrate: settings.bitrate(),
        media_errors,
    })
}

/// Transcodes `src` into a preview proxy at `dst` (short side `short_side`, dense key frames, no audio).
pub fn make_proxy(
    src: &Path,
    dst: &Path,
    short_side: u32,
    progress: impl FnMut(u32, u32) -> bool,
) -> Result<ExportReport, ExportError> {
    let (doc, id) = crate::android::video_document(src, 0)?;
    let (w, h) = mz_media::proxy::proxy_size(doc.root.width, doc.root.height, short_side);
    let mut s = ExportSettings::new(w, h, doc.root.frame_rate, 0, doc.root.duration);
    s.key_frame_interval = mz_media::proxy::PROXY_KEY_FRAME_SECONDS;
    let media = MediaFiles {
        video: HashMap::from([(id, src.to_path_buf())]),
        audio_pcm: HashMap::new(),
        fonts: None,
    };
    export_video(&doc, &s, dst, media, 0, progress)
}
