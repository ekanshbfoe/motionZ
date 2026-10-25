//! Transparent video (ADR-0017): WebM with VP9 colour frames and VP9 alpha frames in
//! `BlockAdditions`. Frames render offscreen and are read back; colour (straight, BT.709 limited
//! range) and alpha (as luma) are fed to two VP9 encoders in byte-buffer mode, preferring the
//! platform's software encoder, which every Android 8+ device ships.

use std::path::Path;
use std::time::{Duration, Instant};

use mz_audio::mixer::has_audio;
use mz_gpu::android_image::HardwareBufferImporter;
use mz_gpu::egl::{EglContext, Target};
use mz_gpu::{Format, Gpu};
use mz_media::android::ndkmedia::{
    Codec, Output, BUFFER_FLAG_CODEC_CONFIG, BUFFER_FLAG_END_OF_STREAM,
};
use mz_media::android::AndroidMediaProvider;
use mz_model::Document;
use mz_render::{RenderRequest, Renderer};
use ndk::media::media_format::MediaFormat;

use super::encoder::{audio_feed, drain, ExportReport, MediaFiles, OPUS};
use super::mux::{Kind, Mux};
use crate::format::{Container, ExportFormat};
use crate::images::unpremultiply;
use crate::plan::ExportSettings;
use crate::report::{self, Stage};
use crate::{err, ExportError};

const VP9: &str = "video/x-vnd.on2.vp9";
const COLOR_FORMAT_YUV420_PLANAR: i32 = 19;
const SOFTWARE_VP9: [&str; 2] = ["c2.android.vp9.encoder", "OMX.google.vp9.encoder"];

fn vp9_encoder(w: u32, h: u32, bitrate: u32, s: &ExportSettings) -> Result<Codec, ExportError> {
    let mut f = MediaFormat::new();
    f.set_str("mime", VP9);
    f.set_i32("width", w as i32);
    f.set_i32("height", h as i32);
    f.set_i32("bitrate", bitrate as i32);
    f.set_f32("frame-rate", s.frame_rate.as_f64() as f32);
    f.set_f32("i-frame-interval", s.key_frame_interval);
    f.set_i32("color-format", COLOR_FORMAT_YUV420_PLANAR);
    // BT.709, limited range, SDR.
    f.set_i32("color-standard", 1);
    f.set_i32("color-range", 2);
    f.set_i32("color-transfer", 3);
    let mut last = None;
    for name in SOFTWARE_VP9 {
        match Codec::by_name(name) {
            Ok(mut c) => match c.configure(&f, None, true) {
                Ok(()) => {
                    c.start().map_err(err("start vp9"))?;
                    return Ok(c);
                }
                Err(e) => last = Some(e.to_string()),
            },
            Err(e) => last = Some(e.to_string()),
        }
    }
    let mut c =
        Codec::encoder(VP9).map_err(|e| ExportError(format!("no VP9 encoder ({e}; {last:?})")))?;
    c.configure(&f, None, true).map_err(err("configure vp9"))?;
    c.start().map_err(err("start vp9"))?;
    Ok(c)
}

/// Straight RGBA → I420 (BT.709 limited range), and alpha → I420 with alpha as luma.
fn to_i420(rgba: &[u8], w: usize, h: usize, color: &mut Vec<u8>, alpha: &mut Vec<u8>) {
    let (cw, ch) = (w / 2, h / 2);
    color.resize(w * h + 2 * cw * ch, 0);
    alpha.resize(w * h + 2 * cw * ch, 128);
    for i in 0..w * h {
        let p = &rgba[i * 4..i * 4 + 4];
        let (r, g, b) = (p[0] as i32, p[1] as i32, p[2] as i32);
        color[i] = (16 + ((47 * r + 157 * g + 16 * b + 128) >> 8)) as u8;
        alpha[i] = p[3];
    }
    let (u0, v0) = (w * h, w * h + cw * ch);
    for y in 0..ch {
        for x in 0..cw {
            let (mut r, mut g, mut b) = (0i32, 0i32, 0i32);
            for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1)] {
                let p = &rgba[((2 * y + dy) * w + 2 * x + dx) * 4..][..3];
                r += p[0] as i32;
                g += p[1] as i32;
                b += p[2] as i32;
            }
            let (r, g, b) = (r / 4, g / 4, b / 4);
            color[u0 + y * cw + x] = (128 + ((-26 * r - 87 * g + 112 * b + 128) >> 8)) as u8;
            color[v0 + y * cw + x] = (128 + ((112 * r - 102 * g - 10 * b + 128) >> 8)) as u8;
        }
    }
}

/// Queues one raw frame, draining outputs while the encoder has no free input.
fn queue(
    codec: &mut Codec,
    data: &[u8],
    pts: i64,
    mut drain_outputs: impl FnMut(&Codec) -> Result<(), ExportError>,
) -> Result<(), ExportError> {
    let deadline = Instant::now() + Duration::from_secs(10);
    loop {
        if let Some(idx) = codec.dequeue_input(Duration::from_millis(5)) {
            let buf = codec.input_buffer(idx);
            if buf.len() < data.len() {
                return Err(ExportError(format!(
                    "VP9 input buffer too small ({} < {})",
                    buf.len(),
                    data.len()
                )));
            }
            buf[..data.len()].copy_from_slice(data);
            return codec
                .queue_input(idx, data.len(), pts, 0)
                .map_err(err("queue frame"));
        }
        drain_outputs(codec)?;
        if Instant::now() > deadline {
            return Err(ExportError("VP9 encoder stalled".into()));
        }
    }
}

fn drain_alpha(
    codec: &Codec,
    mux: &mut Mux,
    eos: &mut bool,
    wait: Duration,
) -> Result<(), ExportError> {
    loop {
        match codec.dequeue_output(wait).map_err(err("dequeue alpha"))? {
            Output::TryAgain => return Ok(()),
            Output::BuffersChanged | Output::FormatChanged => {}
            Output::Buffer(info) => {
                if info.flags & BUFFER_FLAG_CODEC_CONFIG == 0 && info.size > 0 {
                    mux.write_alpha(codec.output_buffer(&info), info.pts_us)?;
                }
                codec.release_output(info.index, false);
                if info.flags & BUFFER_FLAG_END_OF_STREAM != 0 {
                    *eos = true;
                    return Ok(());
                }
            }
        }
    }
}

/// Renders `doc` without its background into a transparent WebM at `out`.
pub fn export_alpha_webm(
    doc: &Document,
    settings: &ExportSettings,
    out: &Path,
    media: MediaFiles,
    key: u64,
    mut progress: impl FnMut(u32, u32) -> bool,
) -> Result<ExportReport, ExportError> {
    if !matches!(settings.format, ExportFormat::Video { alpha: true, .. }) {
        return Err(ExportError("not a transparent video export".into()));
    }
    settings.format.validate().map_err(ExportError)?;
    let started = Instant::now();
    let (w, h) = settings.encoded_size();
    let mut s = settings.clone();
    s.transparent = true;
    let owned = crate::images::prepared(doc, &s);
    let doc = owned.as_ref().unwrap_or(doc);

    let ctx = EglContext::new(Target::Headless).map_err(err("EGL"))?;
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.map_err(err("GPU"))?;
    let importer = HardwareBufferImporter::new(&ctx).map_err(err("hardware buffer import"))?;
    let max = gpu.caps().max_texture_size;
    let mut provider = AndroidMediaProvider::new(importer, media.video.clone(), max);
    let mut renderer = Renderer::new(gpu);
    if let Some(f) = media.fonts.clone() {
        renderer.fonts = f;
    }
    let target = renderer
        .gpu
        .create_target(w, h, Format::Rgba8)
        .map_err(err("target"))?;

    let bitrate = settings.bitrate();
    let mut color = vp9_encoder(w, h, bitrate, settings)?;
    let mut alpha = vp9_encoder(w, h, (bitrate / 3).max(500_000), settings)?;
    let mut media_errors = Vec::new();
    let mut audio = if has_audio(doc) && !media.audio_pcm.is_empty() {
        match audio_feed(settings, &media, OPUS) {
            Ok(a) => Some(a),
            Err(e) => {
                media_errors.push(format!("no Opus encoder, exported without sound: {e}"));
                None
            }
        }
    } else {
        None
    };
    let frame_us = (1e6 / settings.frame_rate.as_f64()).round() as i64;
    let mut mux = Mux::new(
        Container::Webm,
        out,
        [true, audio.is_some()],
        [frame_us, 20_000],
        [VP9, OPUS],
        key,
        None,
    )?
    .with_alpha();
    let mut alpha_eos = false;
    let (mut yuv, mut a_yuv) = (Vec::new(), Vec::new());
    let total = settings.frame_count() as u32;
    let mut frames = 0u32;
    let mut scripts = crate::scripts::resolver();
    report::stage(Stage::Render);
    for job in settings.frames() {
        let frame_doc = crate::scripts::frame(&mut scripts, doc, job.time);
        let req = RenderRequest {
            document: &frame_doc,
            scene: &frame_doc.root,
            time: job.time,
            output: (w, h),
        };
        renderer
            .render(&req, Some(&target), &mut provider)
            .map_err(err("render"))?;
        let mut px = renderer.gpu.read_rgba8(&target).map_err(err("read back"))?;
        unpremultiply(&mut px);
        if let Some(max_h) = report::preview_due() {
            let (pw, ph, small) = report::shrink(&px, w, h, max_h);
            report::preview(frames + 1, pw, ph, small);
        }
        to_i420(&px, w as usize, h as usize, &mut yuv, &mut a_yuv);
        let pts = job.pts_ns / 1000;
        queue(&mut color, &yuv, pts, |c| {
            drain(c, Kind::Video, &mut mux, Duration::ZERO)
        })?;
        queue(&mut alpha, &a_yuv, pts, |c| {
            drain_alpha(c, &mut mux, &mut alpha_eos, Duration::ZERO)
        })?;
        drain(&color, Kind::Video, &mut mux, Duration::ZERO)?;
        drain_alpha(&alpha, &mut mux, &mut alpha_eos, Duration::ZERO)?;
        if let Some(a) = audio.as_mut() {
            a.feed(doc, pts + 200_000)?;
            drain(&a.codec, Kind::Audio, &mut mux, Duration::ZERO)?;
        }
        frames += 1;
        if !progress(frames, total) {
            provider.release(&renderer.gpu);
            return Err(ExportError("cancelled".into()));
        }
    }
    report::stage(Stage::Encode);
    let end_pts = settings.frame_count() * frame_us;
    // An encoder with every output buffer full takes no more input until its output is
    // drained, so drain both while waiting, and give up at the same deadline as the drain.
    let deadline = Instant::now() + Duration::from_secs(60);
    for second in [false, true] {
        let idx = loop {
            report::check_cancel()?;
            if Instant::now() > deadline {
                return Err(ExportError("encoders did not finish".into()));
            }
            let c = if second { &mut alpha } else { &mut color };
            if let Some(i) = c.dequeue_input(Duration::from_millis(10)) {
                break i;
            }
            drain(&color, Kind::Video, &mut mux, Duration::ZERO)?;
            drain_alpha(&alpha, &mut mux, &mut alpha_eos, Duration::ZERO)?;
        };
        let c = if second { &mut alpha } else { &mut color };
        c.queue_input(idx, 0, end_pts, BUFFER_FLAG_END_OF_STREAM)
            .map_err(err("end of stream"))?;
    }
    while !(mux.eos[0] && alpha_eos && mux.eos[1]) {
        report::check_cancel()?;
        if Instant::now() > deadline {
            return Err(ExportError("encoders did not finish".into()));
        }
        if mux.eos[0] && alpha_eos {
            report::stage(Stage::Audio);
        }
        if let Some(a) = audio.as_mut() {
            a.feed(doc, i64::MAX)?;
            drain(&a.codec, Kind::Audio, &mut mux, Duration::from_millis(2))?;
        }
        drain(&color, Kind::Video, &mut mux, Duration::from_millis(5))?;
        drain_alpha(&alpha, &mut mux, &mut alpha_eos, Duration::from_millis(5))?;
    }
    provider.release(&renderer.gpu);
    media_errors.append(&mut provider.errors);
    report::stage(Stage::Package);
    mux.finish()?;
    renderer.gpu.delete_target(target);
    report::verify_container(out, Container::Webm)?;
    Ok(ExportReport {
        frames,
        audio_frames: audio.as_ref().map_or(0, |a| a.fed as u64),
        encoder: color.name(),
        elapsed_ms: started.elapsed().as_millis() as u64,
        bytes: std::fs::metadata(out).map(|m| m.len()).unwrap_or(0),
        width: w,
        height: h,
        bitrate,
        media_errors,
    })
}
