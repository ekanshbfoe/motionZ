use std::collections::HashMap;
use std::path::Path;
use std::sync::Arc;

use mz_gpu::android_image::HardwareBufferImporter;
use mz_gpu::egl::{EglContext, Target};
use mz_gpu::{Format, Gpu};
use mz_media::android::ndkmedia::Extractor;
use mz_media::android::{probe, AndroidMediaProvider};
use mz_model::content::{Content, MediaContent};
use mz_model::paint::Fit;
use mz_model::{
    ClipTiming, Color, Document, Element, Id, MediaItem, MediaKind, Track, Transform, Vec2, Vec3,
};
use mz_render::{RenderRequest, Renderer};
use mz_time::{FrameRate, Lifespan};

use crate::ExportError;

/// Presentation timestamps of every video sample, in file order.
pub fn sample_times_us(path: &Path) -> Result<Vec<i64>, ExportError> {
    let ex = Extractor::open(path).map_err(|e| ExportError(e.to_string()))?;
    let track = (0..ex.track_count())
        .find(|&i| {
            ex.track_format(i)
                .and_then(|mut f| f.str("mime").map(|m| m.starts_with("video/")))
                .unwrap_or(false)
        })
        .ok_or_else(|| ExportError("no video track".into()))?;
    ex.select(track).map_err(|e| ExportError(e.to_string()))?;
    let mut out = Vec::new();
    loop {
        let t = ex.sample_time();
        if t < 0 {
            break;
        }
        out.push(t);
        if !ex.advance() {
            break;
        }
    }
    Ok(out)
}

/// A one-element document showing `path` full-frame, with the media's real metadata.
pub fn video_document(path: &Path, now_ms: i64) -> Result<(Document, Id), ExportError> {
    let info = probe(path).map_err(|e| ExportError(e.to_string()))?;
    let (w, h) = info
        .display_size()
        .ok_or_else(|| ExportError("no video track".into()))?;
    let v = info.video().unwrap();
    let fr = v
        .frame_rate
        .and_then(|f| FrameRate::from_f64(f).ok())
        .unwrap_or(FrameRate::FPS_30);
    let duration_ms = info.duration_us / 1000;
    let mut doc = Document::new("Video", w, h, fr, duration_ms.max(1), now_ms, "device");
    doc.root.background = Color::BLACK;
    let id = Id::new();
    doc.media.insert(
        id,
        MediaItem {
            id,
            kind: MediaKind::Video,
            sha256: String::new(),
            name: path
                .file_name()
                .map(|n| n.to_string_lossy().into_owned())
                .unwrap_or_default(),
            mime: v.mime.clone(),
            byte_len: std::fs::metadata(path).map(|m| m.len()).unwrap_or(0),
            width: Some(v.width),
            height: Some(v.height),
            rotation: v.rotation,
            duration_ms: Some(duration_ms),
            frame_rate: Some(fr),
            has_audio: info.audio().is_some(),
            hdr: v.hdr,
        },
    );
    let mut el = Element::new(
        "Video",
        Lifespan::new(0, duration_ms.max(1)),
        Content::Media(MediaContent {
            media: id,
            size: Vec2::new(w as f32, h as f32),
            fit: Fit::Fill,
            timing: ClipTiming::default(),
            volume: Track::fixed(1.0),
            muted: false,
        }),
    );
    el.transform = Transform::at(Vec3::new(w as f32 / 2.0, h as f32 / 2.0, 0.0));
    doc.root.elements.push(Arc::new(el));
    Ok((doc, id))
}

/// Decodes `path` at each time (ms) through the normal render path and returns RGBA8 frames
/// at `size` (for comparisons against direct renders).
pub fn decode_frames_rgba(
    path: &Path,
    times_ms: &[f64],
    size: (u32, u32),
) -> Result<Vec<Vec<u8>>, ExportError> {
    decode_frames_rgba_via(path, times_ms, size, false)
}

/// [`decode_frames_rgba`], optionally forcing the CPU conversion path.
pub fn decode_frames_rgba_via(
    path: &Path,
    times_ms: &[f64],
    size: (u32, u32),
    cpu_only: bool,
) -> Result<Vec<Vec<u8>>, ExportError> {
    let (doc, id) = video_document(path, 0)?;
    let ctx = EglContext::new(Target::Headless).map_err(|e| ExportError(e.to_string()))?;
    let gpu =
        unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.map_err(|e| ExportError(e.to_string()))?;
    let importer = HardwareBufferImporter::new(&ctx).map_err(|e| ExportError(e.to_string()))?;
    let max = gpu.caps().max_texture_size;
    let mut provider =
        AndroidMediaProvider::new(importer, HashMap::from([(id, path.to_path_buf())]), max);
    if cpu_only {
        provider.set_cpu_only();
    }
    let mut renderer = Renderer::new(gpu);
    let target = renderer
        .gpu
        .create_target(size.0, size.1, Format::Rgba8)
        .map_err(|e| ExportError(e.to_string()))?;
    let mut out = Vec::new();
    for &t in times_ms {
        let req = RenderRequest {
            document: &doc,
            scene: &doc.root,
            time: t,
            output: size,
        };
        renderer
            .render(&req, Some(&target), &mut provider)
            .map_err(|e| ExportError(e.to_string()))?;
        out.push(
            renderer
                .gpu
                .read_rgba8(&target)
                .map_err(|e| ExportError(e.to_string()))?,
        );
    }
    if let Some(e) = provider.errors.first() {
        return Err(ExportError(format!("decode: {e}")));
    }
    provider.release(&renderer.gpu);
    renderer.gpu.delete_target(target);
    Ok(out)
}
