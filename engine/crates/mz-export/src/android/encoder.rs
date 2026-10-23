use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use mz_gpu::android_image::HardwareBufferImporter;
use mz_gpu::egl::{EglContext, Target};
use mz_gpu::Gpu;
use mz_media::android::ndkmedia::{
    Codec, Muxer, Output, BUFFER_FLAG_CODEC_CONFIG, BUFFER_FLAG_END_OF_STREAM,
};
use mz_media::android::AndroidMediaProvider;
use mz_model::{Document, Id};
use mz_render::{RenderRequest, Renderer};
use ndk::media::media_format::MediaFormat;

use crate::plan::ExportSettings;

const COLOR_FORMAT_SURFACE: i32 = 0x7F00_0789;

#[derive(Debug)]
pub struct ExportError(pub String);

impl std::fmt::Display for ExportError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for ExportError {}

fn err<E: std::fmt::Display>(what: &str) -> impl Fn(E) -> ExportError + '_ {
    move |e| ExportError(format!("{what}: {e}"))
}

#[derive(Clone, Debug, Default)]
pub struct ExportReport {
    pub frames: u32,
    pub encoder: String,
    pub elapsed_ms: u64,
    pub bytes: u64,
    pub width: u32,
    pub height: u32,
    pub bitrate: u32,
    pub media_errors: Vec<String>,
}

struct Drain {
    track: Option<usize>,
    eos: bool,
}

fn drain(
    codec: &Codec,
    muxer: &mut Muxer,
    d: &mut Drain,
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
                d.track = Some(muxer.add_track(&f).map_err(err("add track"))?);
                muxer.start().map_err(err("muxer start"))?;
            }
            Output::Buffer(info) => {
                let is_config = info.flags & BUFFER_FLAG_CODEC_CONFIG != 0;
                if !is_config && info.size > 0 {
                    let track = d.track.ok_or_else(|| {
                        ExportError("encoder produced data before its format".into())
                    })?;
                    muxer
                        .write(track, codec.output_buffer(&info), info.pts_us, info.flags)
                        .map_err(err("write sample"))?;
                }
                codec.release_output(info.index, false);
                if info.flags & BUFFER_FLAG_END_OF_STREAM != 0 {
                    d.eos = true;
                    return Ok(());
                }
            }
        }
    }
}

/// Renders `doc` over `settings` into an MP4 at `out`. `media_paths` locates media files by id.
/// `progress(done, total)` is called after each frame; returning false cancels.
pub fn export_mp4(
    doc: &Document,
    settings: &ExportSettings,
    out: &Path,
    media_paths: HashMap<Id, PathBuf>,
    mut progress: impl FnMut(u32, u32) -> bool,
) -> Result<ExportReport, ExportError> {
    let started = Instant::now();
    let (w, h) = settings.encoded_size();
    let mut format = MediaFormat::new();
    format.set_str("mime", settings.codec.mime());
    format.set_i32("width", w as i32);
    format.set_i32("height", h as i32);
    format.set_i32("bitrate", settings.bitrate() as i32);
    format.set_f32("frame-rate", settings.frame_rate.as_f64() as f32);
    format.set_f32("i-frame-interval", settings.key_frame_interval);
    format.set_i32("color-format", COLOR_FORMAT_SURFACE);

    let mut codec = Codec::encoder(settings.codec.mime()).map_err(err("encoder"))?;
    codec
        .configure(&format, None, true)
        .map_err(err("configure encoder"))?;
    let surface = codec.create_input_surface().map_err(err("input surface"))?;
    codec.start().map_err(err("start encoder"))?;
    let mut muxer = Muxer::mp4(out).map_err(err("muxer"))?;

    let ctx = EglContext::new(Target::Window {
        window: surface.ptr().as_ptr().cast(),
        recordable: true,
    })
    .map_err(err("EGL"))?;
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.map_err(err("GPU"))?;
    let importer = HardwareBufferImporter::new(&ctx).map_err(err("hardware buffer import"))?;
    let mut provider = AndroidMediaProvider::new(importer, media_paths);
    let mut renderer = Renderer::new(gpu);
    let mut d = Drain {
        track: None,
        eos: false,
    };
    let total = settings.frame_count() as u32;
    let mut frames = 0u32;
    for job in settings.frames() {
        let req = RenderRequest {
            document: doc,
            scene: &doc.root,
            time: job.time,
            output: (w, h),
        };
        renderer
            .render(&req, None, &mut provider)
            .map_err(err("render"))?;
        ctx.set_presentation_time_ns(job.pts_ns);
        ctx.swap().map_err(err("swap"))?;
        frames += 1;
        drain(&codec, &mut muxer, &mut d, Duration::ZERO)?;
        if !progress(frames, total) {
            provider.release(&renderer.gpu);
            return Err(ExportError("cancelled".into()));
        }
    }
    codec
        .signal_end_of_input_stream()
        .map_err(err("end of stream"))?;
    let deadline = Instant::now() + Duration::from_secs(20);
    while !d.eos {
        if Instant::now() > deadline {
            return Err(ExportError("encoder did not finish".into()));
        }
        drain(&codec, &mut muxer, &mut d, Duration::from_millis(10))?;
    }
    provider.release(&renderer.gpu);
    let media_errors = std::mem::take(&mut provider.errors);
    muxer.stop().map_err(err("muxer stop"))?;
    drop(muxer);
    let encoder = codec.name();
    drop(renderer);
    drop(ctx);
    drop(codec);
    Ok(ExportReport {
        frames,
        encoder,
        elapsed_ms: started.elapsed().as_millis() as u64,
        bytes: std::fs::metadata(out).map(|m| m.len()).unwrap_or(0),
        width: w,
        height: h,
        bitrate: settings.bitrate(),
        media_errors,
    })
}

/// Transcodes `src` into a preview proxy at `dst` (short side `short_side`, dense key frames).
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
    export_mp4(
        &doc,
        &s,
        dst,
        HashMap::from([(id, src.to_path_buf())]),
        progress,
    )
}
