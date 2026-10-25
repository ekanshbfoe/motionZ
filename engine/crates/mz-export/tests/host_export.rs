//! Image and audio exports on the host (Mesa): every format is written from a moving scene and
//! read back by an independent decoder (FFmpeg where installed).

use std::path::PathBuf;
use std::process::Command;
use std::sync::Arc;

use mz_export::audio::export_audio;
use mz_export::images::export_images;
use mz_export::{AudioFormat, ExportFormat, ExportSettings, StillFormat};
use mz_gpu::egl::{EglContext, Target};
use mz_gpu::Gpu;
use mz_model::content::{Content, Geometry, ShapeContent};
use mz_model::paint::Fill;
use mz_model::*;
use mz_render::{ImageProvider, Renderer};
use mz_time::{FrameRate, Lifespan};

struct NoImages;

impl ImageProvider for NoImages {
    fn image(&mut self, _media: Id) -> Option<(u32, u32, Vec<u8>)> {
        None
    }
}

struct Silence;

impl mz_audio::mixer::AudioProvider for Silence {
    fn source(&mut self, _media: Id) -> Option<&mut dyn mz_audio::source::PcmSource> {
        None
    }
}

fn doc() -> Document {
    let mut d = Document::new("x", 64, 48, FrameRate::FPS_30, 1000, 0, "test");
    d.root.background = Color::rgba(0.1, 0.2, 0.3, 1.0);
    let mut e = Element::new(
        "dot",
        Lifespan::new(0, 1000),
        Content::Shape(ShapeContent {
            geometry: Geometry::Ellipse {
                size: Track::fixed(Vec2::new(16.0, 16.0)),
            },
            fill: Fill::solid(Color::rgba(1.0, 0.8, 0.2, 1.0)),
        }),
    );
    e.transform.position = Track::keyed(vec![
        Keyframe::new(0.0, Vec3::new(8.0, 24.0, 0.0)),
        Keyframe::new(1.0, Vec3::new(56.0, 24.0, 0.0)),
    ]);
    d.root.elements = vec![Arc::new(e)];
    d
}

fn out(name: &str) -> PathBuf {
    let d = std::env::temp_dir().join("mz-export-tests");
    std::fs::create_dir_all(&d).unwrap();
    d.join(name)
}

fn frames_by_ffprobe(path: &PathBuf) -> Option<u64> {
    let o = Command::new("ffprobe")
        .args(["-v", "error", "-count_frames", "-select_streams", "v:0"])
        .args(["-show_entries", "stream=nb_read_frames", "-of", "csv=p=0"])
        .arg(path)
        .output()
        .ok()?;
    String::from_utf8_lossy(&o.stdout).trim().parse().ok()
}

#[test]
fn every_image_format_round_trips() {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let d = doc();
    let base = ExportSettings::new(64, 48, FrameRate::FPS_30, 0, 1000);
    let run = |r: &mut Renderer, format: ExportFormat, transparent: bool, name: &str| {
        let s = ExportSettings {
            format,
            transparent,
            ..base.clone()
        };
        let p = out(name);
        let mut calls = 0;
        let rep = export_images(&d, &s, &p, r, &mut NoImages, |_, _| {
            calls += 1;
            true
        })
        .unwrap();
        assert!(rep.bytes > 0 && calls > 0);
        (p, rep)
    };

    let (gif, rep) = run(
        &mut r,
        ExportFormat::Gif {
            global_palette: true,
            dither: false,
            repeat: None,
        },
        false,
        "a.gif",
    );
    assert_eq!(rep.frames, 30);
    let mut dec = gif::DecodeOptions::new();
    dec.set_color_output(gif::ColorOutput::RGBA);
    let mut g = dec.read_info(std::fs::File::open(&gif).unwrap()).unwrap();
    let mut first = None;
    let mut n = 0;
    while let Some(f) = g.read_next_frame().unwrap() {
        n += 1;
        first.get_or_insert_with(|| f.buffer.to_vec());
    }
    assert_eq!(n, 30);
    // The background colour survives the palette (0.1, 0.2, 0.3 → 26, 51, 77 ± a little).
    let px = &first.unwrap()[..4];
    assert!(
        (px[0] as i32 - 26).abs() <= 4 && (px[2] as i32 - 77).abs() <= 4,
        "{px:?}"
    );

    let (webp, _) = run(&mut r, ExportFormat::Webp { loops: 0 }, true, "a.webp");
    let mut w =
        image_webp::WebPDecoder::new(std::io::BufReader::new(std::fs::File::open(&webp).unwrap()))
            .unwrap();
    assert_eq!(w.num_frames(), 30);
    assert!(w.has_alpha());
    let mut buf = vec![0; w.output_buffer_size().unwrap()];
    w.read_frame(&mut buf).unwrap();
    assert_eq!(buf[3], 0, "transparent background");
    let dot = (24 * 64 + 8) * 4;
    assert_eq!(buf[dot + 3], 255, "the dot is opaque");
    assert!(
        buf[dot] > 240 && buf[dot + 1] > 190,
        "{:?}",
        &buf[dot..dot + 4]
    );

    let (zip, _) = run(&mut r, ExportFormat::PngSequence, true, "a.zip");
    let z = zip::ZipArchive::new(std::fs::File::open(&zip).unwrap()).unwrap();
    assert_eq!(z.len(), 30);

    let (png, rep) = run(
        &mut r,
        ExportFormat::Still {
            format: StillFormat::Png,
            at_ms: 500,
        },
        false,
        "a.png",
    );
    assert_eq!(rep.frames, 1);
    let img = png::Decoder::new(std::io::BufReader::new(std::fs::File::open(&png).unwrap()));
    let mut rd = img.read_info().unwrap();
    let mut px = vec![0; rd.output_buffer_size().unwrap()];
    rd.next_frame(&mut px).unwrap();
    // Half way, the dot is in the middle.
    let mid = (24 * 64 + 32) * 4;
    assert!(px[mid] > 240, "{:?}", &px[mid..mid + 4]);

    let (jpg, _) = run(
        &mut r,
        ExportFormat::Still {
            format: StillFormat::Jpeg { quality: 90 },
            at_ms: 0,
        },
        false,
        "a.jpg",
    );
    assert_eq!(&std::fs::read(&jpg).unwrap()[..2], &[0xFF, 0xD8]);

    // An independent reader, where installed.
    for p in [&gif, &webp] {
        if let Some(n) = frames_by_ffprobe(p) {
            assert_eq!(n, 30, "{p:?}");
        }
    }
}

#[test]
fn wav_and_flac_cover_the_range() {
    let d = doc();
    for (format, name) in [(AudioFormat::Wav, "a.wav"), (AudioFormat::Flac, "a.flac")] {
        let s = ExportSettings {
            format: ExportFormat::Audio(format),
            ..ExportSettings::new(64, 48, FrameRate::FPS_30, 250, 1000)
        };
        let p = out(name);
        let rep = export_audio(&d, &s, &p, &mut Silence, |_, _| true).unwrap();
        assert_eq!(rep.frames, 36000, "0.75 s at 48 kHz");
        if format == AudioFormat::Flac {
            let r = claxon::FlacReader::open(&p).unwrap();
            assert_eq!(r.streaminfo().samples, Some(36000));
        } else {
            assert_eq!(std::fs::metadata(&p).unwrap().len(), 44 + 36000 * 4);
        }
    }
}

#[test]
fn unfinished_exports_never_take_the_final_name() {
    let d = doc();
    let s = ExportSettings {
        format: ExportFormat::Audio(AudioFormat::Wav),
        ..ExportSettings::new(64, 48, FrameRate::FPS_30, 0, 1000)
    };
    let p = out("partial.wav");
    let part = out("partial.wav.part");
    let _ = std::fs::remove_file(&p);
    export_audio(&d, &s, &p, &mut Silence, |_, _| {
        assert!(!p.exists(), "written under a temporary name");
        assert!(part.exists());
        true
    })
    .unwrap();
    assert!(p.exists() && !part.exists());
    // A cancelled export leaves nothing behind.
    std::fs::remove_file(&p).unwrap();
    assert!(export_audio(&d, &s, &p, &mut Silence, |_, _| false).is_err());
    assert!(!p.exists() && !part.exists());
}

#[test]
fn exports_evaluate_expressions() {
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let mut d = doc();
    // The dot's keyframes are overridden by an expression: it sits at x = time × 100.
    let dot = std::sync::Arc::make_mut(&mut d.root.elements[0]);
    dot.transform.position.expression = Some("[time * 100, 10]".into());
    let s = ExportSettings {
        format: ExportFormat::Still {
            format: StillFormat::Png,
            at_ms: 300,
        },
        ..ExportSettings::new(64, 48, FrameRate::FPS_30, 0, 1000)
    };
    let p = out("expr.png");
    export_images(&d, &s, &p, &mut r, &mut NoImages, |_, _| true).unwrap();
    let img = png::Decoder::new(std::io::BufReader::new(std::fs::File::open(&p).unwrap()));
    let mut rd = img.read_info().unwrap();
    let mut px = vec![0; rd.output_buffer_size().unwrap()];
    rd.next_frame(&mut px).unwrap();
    let at = |x: usize, y: usize| px[(y * 64 + x) * 4];
    assert!(at(30, 10) > 240, "the dot follows the expression");
    assert!(at(30, 24) < 100, "not its keyframed place");
}

/// Records an export's telemetry.
#[derive(Clone, Default)]
struct Telemetry(std::sync::Arc<std::sync::Mutex<(Vec<mz_export::report::Stage>, u64)>>);

impl mz_export::report::Sink for Telemetry {
    fn stage(&mut self, stage: mz_export::report::Stage) {
        let mut g = self.0.lock().unwrap();
        if g.0.last() != Some(&stage) {
            g.0.push(stage);
        }
    }
    fn bytes(&mut self, bytes: u64) {
        self.0.lock().unwrap().1 = bytes;
    }
}

#[test]
fn exports_report_their_stages_and_bytes() {
    use mz_export::report::{with_sink, Stage};
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let d = doc();

    let t = Telemetry::default();
    let s = ExportSettings {
        format: ExportFormat::Gif {
            global_palette: false,
            dither: false,
            repeat: None,
        },
        ..ExportSettings::new(64, 48, FrameRate::FPS_30, 0, 500)
    };
    let p = out("telemetry.gif");
    with_sink(Box::new(t.clone()), || {
        export_images(&d, &s, &p, &mut r, &mut NoImages, |_, _| true).unwrap()
    });
    let (stages, bytes) = t.0.lock().unwrap().clone();
    assert_eq!(stages, [Stage::Render, Stage::Package, Stage::Verify]);
    assert_eq!(bytes, std::fs::metadata(&p).unwrap().len());

    let t = Telemetry::default();
    let s = ExportSettings {
        format: ExportFormat::Audio(AudioFormat::Wav),
        ..ExportSettings::new(64, 48, FrameRate::FPS_30, 0, 500)
    };
    let p = out("telemetry.wav");
    with_sink(Box::new(t.clone()), || {
        export_audio(&d, &s, &p, &mut Silence, |_, _| true).unwrap()
    });
    let (stages, bytes) = t.0.lock().unwrap().clone();
    assert_eq!(stages, [Stage::Audio, Stage::Package, Stage::Verify]);
    assert_eq!(bytes, std::fs::metadata(&p).unwrap().len());
}

/// Asks for a preview of every frame.
struct EveryFrame(std::sync::Arc<std::sync::Mutex<Vec<(u32, u32, u32)>>>);

impl mz_export::report::Sink for EveryFrame {
    fn stage(&mut self, _: mz_export::report::Stage) {}
    fn bytes(&mut self, _: u64) {}
    fn preview_due(&mut self) -> Option<u32> {
        Some(12)
    }
    fn preview(&mut self, frame: u32, w: u32, h: u32, rgba: Vec<u8>) {
        assert_eq!(rgba.len() as u32, w * h * 4);
        self.0.lock().unwrap().push((frame, w, h));
    }
}

#[test]
fn preview_frames_never_change_the_output() {
    use mz_export::report::with_sink;
    let ctx = EglContext::new(Target::Headless).unwrap();
    let gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
    let mut r = Renderer::new(gpu);
    let d = doc();
    let s = ExportSettings {
        format: ExportFormat::Webp { loops: 0 },
        ..ExportSettings::new(64, 48, FrameRate::FPS_30, 0, 300)
    };
    let (plain, watched) = (out("plain.webp"), out("watched.webp"));
    export_images(&d, &s, &plain, &mut r, &mut NoImages, |_, _| true).unwrap();
    let seen = std::sync::Arc::new(std::sync::Mutex::new(Vec::new()));
    with_sink(Box::new(EveryFrame(seen.clone())), || {
        export_images(&d, &s, &watched, &mut r, &mut NoImages, |_, _| true).unwrap()
    });
    assert_eq!(
        std::fs::read(&plain).unwrap(),
        std::fs::read(&watched).unwrap()
    );
    let seen = seen.lock().unwrap();
    assert_eq!(seen.len(), 9);
    assert_eq!(seen[0], (1, 16, 12));
}
