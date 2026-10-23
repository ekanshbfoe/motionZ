//! Export and media self-checks (P5). The real work needs Android's codecs; on other hosts
//! these return an error.

use anyhow::{bail, Result};

pub struct ExportSummary {
    pub frames: u32,
    pub encoder: String,
    pub elapsed_ms: u64,
    pub bytes: u64,
    pub width: u32,
    pub height: u32,
    pub bitrate: u32,
    pub media_errors: Vec<String>,
}

pub struct PtsSummary {
    pub frames: u32,
    pub expected_frames: u32,
    pub max_error_us: i64,
    pub monotonic: bool,
    pub ok: bool,
}

#[cfg(target_os = "android")]
mod imp {
    use std::collections::HashMap;
    use std::path::Path;

    use anyhow::{anyhow, Result};
    use mz_export::android::{
        decode_frames_rgba, export_mp4, sample_times_us, video_document, ExportReport,
    };
    use mz_export::verify::{check_pts, psnr_rgb};
    use mz_export::ExportSettings;
    use mz_gpu::egl::{EglContext, Target};
    use mz_gpu::Gpu;
    use mz_render::{NoImages, RenderRequest, Renderer};
    use mz_time::FrameRate;

    use super::{ExportSummary, PtsSummary};
    use crate::demo::demo_document;

    fn summary(r: ExportReport) -> ExportSummary {
        ExportSummary {
            frames: r.frames,
            encoder: r.encoder,
            elapsed_ms: r.elapsed_ms,
            bytes: r.bytes,
            width: r.width,
            height: r.height,
            bitrate: r.bitrate,
            media_errors: r.media_errors,
        }
    }

    fn rate(fps: u32) -> Result<FrameRate> {
        FrameRate::new(fps, 1).map_err(|e| anyhow!("{e}"))
    }

    pub fn export_demo(
        out: &str,
        width: u32,
        height: u32,
        fps: u32,
        ms: i64,
    ) -> Result<ExportSummary> {
        let doc = demo_document(0);
        let s = ExportSettings::new(width, height, rate(fps)?, 0, ms);
        Ok(summary(
            export_mp4(&doc, &s, Path::new(out), HashMap::new(), |_, _| true)
                .map_err(|e| anyhow!("{e}"))?,
        ))
    }

    pub fn export_video_copy(src: &str, out: &str, ms: i64) -> Result<ExportSummary> {
        let (doc, id) = video_document(Path::new(src), 0).map_err(|e| anyhow!("{e}"))?;
        let s = ExportSettings::new(
            doc.root.width,
            doc.root.height,
            doc.root.frame_rate,
            0,
            ms.min(doc.root.duration),
        );
        let paths = HashMap::from([(id, src.into())]);
        Ok(summary(
            export_mp4(&doc, &s, Path::new(out), paths, |_, _| true).map_err(|e| anyhow!("{e}"))?,
        ))
    }

    pub fn check_export_pts(path: &str, fps: u32, ms: i64) -> Result<PtsSummary> {
        let actual = sample_times_us(Path::new(path)).map_err(|e| anyhow!("{e}"))?;
        let s = ExportSettings::new(2, 2, rate(fps)?, 0, ms);
        let planned: Vec<i64> = s.frames().map(|f| f.pts_ns).collect();
        let c = check_pts(actual, &planned);
        Ok(PtsSummary {
            frames: c.frames as u32,
            expected_frames: c.expected_frames as u32,
            max_error_us: c.max_error_us,
            monotonic: c.monotonic,
            ok: c.ok(),
        })
    }

    /// PSNR (dB) between the exported demo decoded at each time and the demo rendered directly.
    pub fn compare_demo_export(
        path: &str,
        width: u32,
        height: u32,
        times_ms: Vec<f64>,
    ) -> Result<Vec<f64>> {
        let decoded = decode_frames_rgba(Path::new(path), &times_ms, (width, height))
            .map_err(|e| anyhow!("{e}"))?;
        let doc = demo_document(0);
        let ctx = EglContext::new(Target::Headless).map_err(|e| anyhow!("{e}"))?;
        let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.map_err(|e| anyhow!("{e}"))?;
        let mut r = Renderer::new(gpu);
        let mut out = Vec::new();
        for (t, dec) in times_ms.iter().zip(decoded) {
            let req = RenderRequest {
                document: &doc,
                scene: &doc.root,
                time: *t,
                output: (width, height),
            };
            let direct = r
                .render_to_rgba8(&req, &mut NoImages)
                .map_err(|e| anyhow!("{e}"))?;
            out.push(psnr_rgb(&direct, &dec));
        }
        Ok(out)
    }
}

#[cfg(not(target_os = "android"))]
mod imp {
    use anyhow::{bail, Result};

    use super::{ExportSummary, PtsSummary};

    pub fn export_demo(_: &str, _: u32, _: u32, _: u32, _: i64) -> Result<ExportSummary> {
        bail!("export needs Android's codecs")
    }
    pub fn export_video_copy(_: &str, _: &str, _: i64) -> Result<ExportSummary> {
        bail!("export needs Android's codecs")
    }
    pub fn check_export_pts(_: &str, _: u32, _: i64) -> Result<PtsSummary> {
        bail!("inspection needs Android's codecs")
    }
    pub fn compare_demo_export(_: &str, _: u32, _: u32, _: Vec<f64>) -> Result<Vec<f64>> {
        bail!("decoding needs Android's codecs")
    }
}

/// Renders the demo scene to an H.264 MP4 at `out_path`.
pub fn export_demo_mp4(
    out_path: String,
    width: u32,
    height: u32,
    fps: u32,
    duration_ms: i64,
) -> Result<ExportSummary> {
    if duration_ms <= 0 {
        bail!("duration must be positive");
    }
    imp::export_demo(&out_path, width, height, fps, duration_ms)
}

/// Exports a one-layer project showing the video at `src_path` (the P5 MVP path: decode → render → encode).
pub fn export_video_copy(
    src_path: String,
    out_path: String,
    duration_ms: i64,
) -> Result<ExportSummary> {
    imp::export_video_copy(&src_path, &out_path, duration_ms)
}

/// Checks an exported file's frame count and timestamps against the export plan.
pub fn check_export_pts(path: String, fps: u32, duration_ms: i64) -> Result<PtsSummary> {
    imp::check_export_pts(&path, fps, duration_ms)
}

/// Decodes the exported demo at `times_ms` and returns PSNR (dB) against direct renders.
pub fn compare_demo_export(
    path: String,
    width: u32,
    height: u32,
    times_ms: Vec<f64>,
) -> Result<Vec<f64>> {
    imp::compare_demo_export(&path, width, height, times_ms)
}
