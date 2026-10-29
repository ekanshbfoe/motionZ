//! Export and media self-checks (P5). The real work needs Android's codecs; on other hosts
//! these return an error.

use anyhow::{bail, Result};

#[derive(Clone, Debug)]
pub struct ExportSummary {
    pub frames: u32,
    /// Audio frames (48 kHz) written; 0 when the export has no audio track.
    pub audio_frames: u64,
    pub encoder: String,
    pub elapsed_ms: u64,
    pub bytes: u64,
    pub width: u32,
    pub height: u32,
    pub bitrate: u32,
    pub media_errors: Vec<String>,
}

pub struct VideoProbe {
    pub width: u32,
    pub height: u32,
    pub rotation: u32,
    pub duration_ms: i64,
    pub mime: String,
    pub hdr: bool,
}

pub struct AvSyncReport {
    pub flashes_ms: Vec<f64>,
    pub onsets_ms: Vec<f64>,
    /// Onset minus flash for each flash, ms.
    pub offsets_ms: Vec<f64>,
    pub max_abs_offset_ms: f64,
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
    use mz_audio::pcmfile::{PcmFile, PcmWriter};
    use mz_audio::source::PcmSource;
    use mz_export::android::{
        decode_frames_rgba, export_video, sample_times_us, video_document, ExportReport, MediaFiles,
    };
    use mz_export::verify::{av_offsets_ms, check_pts, flash_times_ms, onset_times_ms, psnr_rgb};
    use mz_export::ExportSettings;
    use mz_gpu::egl::{EglContext, Target};
    use mz_gpu::Gpu;
    use mz_media::android::decode_audio_to_pcm;
    use mz_render::{NoImages, RenderRequest, Renderer};
    use mz_time::FrameRate;

    use super::{AvSyncReport, ExportSummary, PtsSummary, VideoProbe};
    use crate::demo::{av_sync_document, beep_samples, demo_document};
    use mz_export::android::make_proxy;

    pub fn proxy(src: &str, dst: &str, short_side: u32) -> Result<ExportSummary> {
        Ok(summary(
            make_proxy(Path::new(src), Path::new(dst), short_side, |_, _| true)
                .map_err(|e| anyhow!("{e}"))?,
        ))
    }

    pub fn probe(path: &str) -> Result<VideoProbe> {
        let info = mz_media::android::probe(Path::new(path)).map_err(|e| anyhow!("{e}"))?;
        let v = info.video().ok_or_else(|| anyhow!("no video track"))?;
        Ok(VideoProbe {
            width: v.width,
            height: v.height,
            rotation: v.rotation as u32,
            duration_ms: info.duration_us / 1000,
            mime: v.mime.clone(),
            hdr: v.hdr,
        })
    }

    fn summary(r: ExportReport) -> ExportSummary {
        ExportSummary {
            frames: r.frames,
            audio_frames: r.audio_frames,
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
            export_video(
                &doc,
                &s,
                Path::new(out),
                MediaFiles::default(),
                0,
                |_, _| true,
            )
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
        let mut media = MediaFiles {
            video: HashMap::from([(id, src.into())]),
            audio_pcm: HashMap::new(),
            fonts: None,
        };
        if doc.media[&id].has_audio {
            let pcm = format!("{out}.audio.pcm");
            decode_audio_to_pcm(Path::new(src), Path::new(&pcm)).map_err(|e| anyhow!("{e}"))?;
            media.audio_pcm.insert(id, pcm.into());
        }
        let r = export_video(&doc, &s, Path::new(out), media, 0, |_, _| true)
            .map_err(|e| anyhow!("{e}"));
        let _ = std::fs::remove_file(format!("{out}.audio.pcm"));
        Ok(summary(r?))
    }

    pub fn export_av_sync(out: &str, fps: u32, seconds: i64) -> Result<ExportSummary> {
        let fr = rate(fps)?;
        let (doc, id) = av_sync_document(fr, seconds);
        let pcm = format!("{out}.beeps.pcm");
        let mut w = PcmWriter::create(Path::new(&pcm), 48_000, 1)?;
        w.write_f32(&beep_samples(seconds))?;
        w.finish()?;
        let s = ExportSettings::new(doc.root.width, doc.root.height, fr, 0, seconds * 1000);
        let media = MediaFiles {
            video: HashMap::new(),
            audio_pcm: HashMap::from([(id, pcm.clone().into())]),
            fonts: None,
        };
        let r = export_video(&doc, &s, Path::new(out), media, 0, |_, _| true)
            .map_err(|e| anyhow!("{e}"));
        let _ = std::fs::remove_file(&pcm);
        Ok(summary(r?))
    }

    pub fn analyze_av_sync(path: &str, fps: u32, seconds: i64) -> Result<AvSyncReport> {
        let fr = rate(fps)?;
        let frames = fr.frame_count(seconds * 1000);
        let times: Vec<f64> = (0..frames)
            .map(|n| fr.frame_pts_ns(n) as f64 / 1e6 + 1.0)
            .collect();
        let decoded =
            decode_frames_rgba(Path::new(path), &times, (64, 36)).map_err(|e| anyhow!("{e}"))?;
        let lumas: Vec<f32> = decoded
            .iter()
            .map(|px| {
                px.chunks_exact(4)
                    .map(|p| 0.2126 * p[0] as f32 + 0.7152 * p[1] as f32 + 0.0722 * p[2] as f32)
                    .sum::<f32>()
                    / (px.len() / 4) as f32
            })
            .collect();
        let flashes = flash_times_ms(&lumas, 1000.0 / fr.as_f64(), 128.0);
        let pcm = format!("{path}.check.pcm");
        decode_audio_to_pcm(Path::new(path), Path::new(&pcm)).map_err(|e| anyhow!("{e}"))?;
        let mut f = PcmFile::open(Path::new(&pcm))?;
        let n = f.frames().unwrap_or(0) as usize;
        let ch = f.channels();
        let mut buf = vec![0.0f32; n * ch];
        f.read(0, &mut buf);
        let rate_hz = f.sample_rate();
        let _ = std::fs::remove_file(&pcm);
        let mono: Vec<f32> = buf
            .chunks_exact(ch)
            .map(|c| c.iter().sum::<f32>() / ch as f32)
            .collect();
        let onsets = onset_times_ms(&mono, rate_hz, 0.05, 200.0);
        let offsets = av_offsets_ms(&flashes, &onsets);
        let max_abs = offsets.iter().fold(0.0f64, |m, d| m.max(d.abs()));
        Ok(AvSyncReport {
            flashes_ms: flashes,
            onsets_ms: onsets,
            offsets_ms: offsets,
            max_abs_offset_ms: max_abs,
        })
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

#[cfg(target_os = "android")]
mod frames {
    use std::path::Path;

    use anyhow::{anyhow, Result};
    use mz_export::android::decode_frames_rgba_via;

    pub fn decode(
        path: &str,
        times_ms: Vec<f64>,
        width: u32,
        height: u32,
        cpu_only: bool,
    ) -> Result<Vec<Vec<u8>>> {
        decode_frames_rgba_via(Path::new(path), &times_ms, (width, height), cpu_only)
            .map_err(|e| anyhow!("{e}"))
    }
}

#[cfg(not(target_os = "android"))]
mod frames {
    use anyhow::{bail, Result};

    pub fn decode(_: &str, _: Vec<f64>, _: u32, _: u32, _: bool) -> Result<Vec<Vec<u8>>> {
        bail!("decoding needs Android's codecs")
    }
}

#[cfg(not(target_os = "android"))]
mod imp {
    use anyhow::{bail, Result};

    use super::{AvSyncReport, ExportSummary, PtsSummary, VideoProbe};

    pub fn export_av_sync(_: &str, _: u32, _: i64) -> Result<ExportSummary> {
        bail!("export needs Android's codecs")
    }
    pub fn analyze_av_sync(_: &str, _: u32, _: i64) -> Result<AvSyncReport> {
        bail!("decoding needs Android's codecs")
    }
    pub fn proxy(_: &str, _: &str, _: u32) -> Result<ExportSummary> {
        bail!("proxies need Android's codecs")
    }
    pub fn probe(_: &str) -> Result<VideoProbe> {
        bail!("probing needs Android's media framework")
    }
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

/// Transcodes `src_path` into a preview proxy with the given short side.
pub fn make_proxy(src_path: String, dst_path: String, short_side: u32) -> Result<ExportSummary> {
    imp::proxy(&src_path, &dst_path, short_side)
}

/// Size, rotation, duration and codec of a video file.
pub fn probe_video(path: String) -> Result<VideoProbe> {
    imp::probe(&path)
}

/// Exports the A/V sync fixture (a flash and a beep every second) to `out_path`.
pub fn export_av_sync(out_path: String, fps: u32, seconds: i64) -> Result<ExportSummary> {
    imp::export_av_sync(&out_path, fps, seconds)
}

/// Finds flash frames and beep onsets in an exported fixture and measures their offsets.
pub fn analyze_av_sync(path: String, fps: u32, seconds: i64) -> Result<AvSyncReport> {
    imp::analyze_av_sync(&path, fps, seconds)
}

/// Decodes a video at `times_ms` into top-down RGBA8 frames of `width`×`height` (test reports).
pub fn decode_frames_rgba(
    path: String,
    times_ms: Vec<f64>,
    width: u32,
    height: u32,
) -> Result<Vec<Vec<u8>>> {
    frames::decode(&path, times_ms, width, height, false)
}

/// [`decode_frames_rgba`] through the CPU conversion path only (device checks of the decoder
/// fallback that GPUs without external images take).
pub fn decode_frames_rgba_cpu(
    path: String,
    times_ms: Vec<f64>,
    width: u32,
    height: u32,
) -> Result<Vec<Vec<u8>>> {
    frames::decode(&path, times_ms, width, height, true)
}

/// Marks every track of the MP4/MOV at `path` as rotated by `degrees` (0, 90, 180 or 270) in its
/// `tkhd` matrix, the way phone cameras store portrait video (device checks of rotation).
pub fn tag_mp4_rotation(path: String, degrees: u32) -> Result<()> {
    let mut data = std::fs::read(&path)?;
    let n = set_tkhd_rotation(&mut data, degrees)?;
    if n == 0 {
        bail!("no track header in {path}");
    }
    std::fs::write(&path, data)?;
    Ok(())
}

/// Writes the rotation matrix into every `tkhd` box inside `moov/trak`; returns how many.
fn set_tkhd_rotation(data: &mut [u8], degrees: u32) -> Result<usize> {
    const ONE: i32 = 0x1_0000;
    let (a, b, c, d) = match degrees {
        0 => (ONE, 0, 0, ONE),
        90 => (0, ONE, -ONE, 0),
        180 => (-ONE, 0, 0, -ONE),
        270 => (0, -ONE, ONE, 0),
        _ => bail!("rotation must be 0, 90, 180 or 270"),
    };
    let matrix = [a, b, 0, c, d, 0, 0, 0, 0x4000_0000];
    let mut found = 0;
    walk_boxes(data, 0, data.len(), &mut |data, body| {
        // Matrix after version/flags, times, ids and duration (v0: 36 bytes, v1: 48).
        let at = body + if data[body] == 1 { 52 } else { 40 };
        for (i, v) in matrix.iter().enumerate() {
            data[at + i * 4..at + i * 4 + 4].copy_from_slice(&v.to_be_bytes());
        }
        found += 1;
    })?;
    Ok(found)
}

/// Visits `tkhd` boxes under `moov`/`trak` between `from` and `to`.
fn walk_boxes(
    data: &mut [u8],
    from: usize,
    to: usize,
    on_tkhd: &mut dyn FnMut(&mut [u8], usize),
) -> Result<()> {
    let mut at = from;
    while at + 8 <= to {
        let size = u32::from_be_bytes(data[at..at + 4].try_into()?) as usize;
        let kind: [u8; 4] = data[at + 4..at + 8].try_into()?;
        let (header, size) = match size {
            1 if at + 16 <= to => (
                16,
                u64::from_be_bytes(data[at + 8..at + 16].try_into()?) as usize,
            ),
            0 => (8, to - at),
            s => (8, s),
        };
        if size < header || at + size > to {
            bail!("malformed box at byte {at}");
        }
        match &kind {
            b"moov" | b"trak" => walk_boxes(data, at + header, at + size, on_tkhd)?,
            // Version 0 headers hold 84 bytes, version 1 headers 96.
            b"tkhd"
                if size > header
                    && size >= header + if data[at + header] == 1 { 96 } else { 84 } =>
            {
                on_tkhd(data, at + header)
            }
            _ => {}
        }
        at += size;
    }
    Ok(())
}

#[cfg(test)]
mod rotation_tests {
    use super::set_tkhd_rotation;

    fn mp4_box(kind: &[u8; 4], body: &[u8]) -> Vec<u8> {
        let mut v = ((body.len() + 8) as u32).to_be_bytes().to_vec();
        v.extend_from_slice(kind);
        v.extend_from_slice(body);
        v
    }

    fn file(version: u8) -> Vec<u8> {
        let mut tkhd = vec![0u8; if version == 1 { 96 } else { 84 }];
        tkhd[0] = version;
        let trak = mp4_box(b"trak", &mp4_box(b"tkhd", &tkhd));
        let mut f = mp4_box(b"ftyp", b"isom\0\0\0\0");
        f.extend(mp4_box(b"moov", &trak));
        f.extend(mp4_box(b"mdat", &[7; 16]));
        f
    }

    fn matrix(f: &[u8], version: u8) -> Vec<i32> {
        let tkhd = f.windows(4).position(|w| w == b"tkhd").unwrap() + 4;
        let at = tkhd + if version == 1 { 52 } else { 40 };
        (0..9)
            .map(|i| i32::from_be_bytes(f[at + i * 4..at + i * 4 + 4].try_into().unwrap()))
            .collect()
    }

    #[test]
    fn writes_the_rotation_matrix_for_both_versions() {
        for version in [0, 1] {
            let mut f = file(version);
            let before = f.len();
            assert_eq!(set_tkhd_rotation(&mut f, 90).unwrap(), 1);
            assert_eq!(f.len(), before);
            assert_eq!(
                matrix(&f, version),
                [0, 0x10000, 0, -0x10000, 0, 0, 0, 0, 0x4000_0000]
            );
            assert!(f.ends_with(&[7; 16]), "media data untouched");
        }
    }

    #[test]
    fn refuses_odd_angles_and_broken_files() {
        assert!(set_tkhd_rotation(&mut file(0), 45).is_err());
        let mut f = file(0);
        f[3] = 0xff; // ftyp claims more bytes than the file has
        assert!(set_tkhd_rotation(&mut f, 90).is_err());
        assert_eq!(
            set_tkhd_rotation(&mut b"\0\0\0\x08free".to_vec(), 90).unwrap(),
            0
        );
    }
}
