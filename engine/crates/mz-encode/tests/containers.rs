//! Container writers against FFmpeg: elementary streams from FFmpeg's encoders are muxed by
//! our writers, then probed and fully decoded by FFmpeg. Skipped when `ffmpeg` is not installed.

use std::path::{Path, PathBuf};
use std::process::Command;

use mz_encode::mkv::{MkvWriter, Track, TrackKind};
use mz_encode::mov::{MovCodec, MovTrack, MovWriter};
use mz_encode::nal;

fn have_ffmpeg() -> bool {
    Command::new("ffmpeg").arg("-version").output().is_ok()
}

/// A scratch path private to the calling test: tests run in parallel and share file names.
fn tmp(name: &str) -> PathBuf {
    let test = std::thread::current()
        .name()
        .unwrap_or("main")
        .replace("::", "-");
    let d = std::env::temp_dir()
        .join(format!("mz-encode-tests-{}", std::process::id()))
        .join(test);
    std::fs::create_dir_all(&d).unwrap();
    d.join(name)
}

fn ffmpeg(args: &[&str]) {
    let o = Command::new("ffmpeg")
        .args(["-v", "error", "-y"])
        .args(args)
        .output()
        .unwrap();
    assert!(o.status.success(), "{}", String::from_utf8_lossy(&o.stderr));
}

/// `(codec, frames, width, height)` per stream, frames counted by decoding.
fn probe(path: &Path) -> Vec<(String, u64, u64, u64)> {
    let o = Command::new("ffprobe")
        .args(["-v", "error", "-count_frames", "-show_entries"])
        .arg("stream=codec_name,nb_read_frames,width,height")
        .args(["-of", "csv=p=0"])
        .arg(path)
        .output()
        .unwrap();
    assert!(o.status.success(), "{}", String::from_utf8_lossy(&o.stderr));
    String::from_utf8_lossy(&o.stdout)
        .lines()
        .filter(|l| !l.is_empty())
        .map(|l| {
            let f: Vec<&str> = l.split(',').collect();
            let n = |i: usize| f.get(i).and_then(|v| v.parse().ok()).unwrap_or(0);
            // Video rows: codec,width,height,frames; audio rows: codec,frames.
            if f.len() >= 4 {
                (f[0].to_owned(), n(3), n(1), n(2))
            } else {
                (f[0].to_owned(), n(1), 0, 0)
            }
        })
        .collect()
}

/// Decodes everything; FFmpeg must report no errors.
fn decodes_cleanly(path: &Path) {
    let o = Command::new("ffmpeg")
        .args(["-v", "error", "-i"])
        .arg(path)
        .args(["-f", "null", "-"])
        .output()
        .unwrap();
    assert!(
        o.status.success() && o.stderr.is_empty(),
        "{}",
        String::from_utf8_lossy(&o.stderr)
    );
}

/// Access units of an Annex-B stream encoded with access unit delimiters.
fn access_units(data: &[u8], hevc: bool) -> Vec<Vec<u8>> {
    let aud = if hevc { 35 } else { 9 };
    let mut out: Vec<Vec<u8>> = Vec::new();
    for n in nal::split_annexb(data) {
        if nal::nal_type(n, hevc) == aud || out.is_empty() {
            out.push(Vec::new());
        }
        let au = out.last_mut().unwrap();
        au.extend_from_slice(&[0, 0, 0, 1]);
        au.extend_from_slice(n);
    }
    out
}

/// `(AudioSpecificConfig, frames)` of an ADTS stream.
fn adts(data: &[u8]) -> (Vec<u8>, Vec<Vec<u8>>) {
    let mut frames = Vec::new();
    let mut i = 0;
    let mut asc = Vec::new();
    while i + 7 <= data.len() {
        let h = &data[i..i + 7];
        let len = (((h[3] & 3) as usize) << 11) | ((h[4] as usize) << 3) | (h[5] as usize >> 5);
        let header = if h[1] & 1 == 1 { 7 } else { 9 };
        if asc.is_empty() {
            let profile = (h[2] >> 6) + 1;
            let freq = (h[2] >> 2) & 0xF;
            let ch = ((h[2] & 1) << 2) | (h[3] >> 6);
            let v: u16 = ((profile as u16) << 11) | ((freq as u16) << 7) | ((ch as u16) << 3);
            asc = v.to_be_bytes().to_vec();
        }
        frames.push(data[i + header..i + len].to_vec());
        i += len;
    }
    (asc, frames)
}

/// Frames of an IVF file with their key-frame flags.
fn ivf(data: &[u8]) -> Vec<(Vec<u8>, bool)> {
    let mut i = u16::from_le_bytes([data[6], data[7]]) as usize;
    let mut out = Vec::new();
    while i + 12 <= data.len() {
        let n = u32::from_le_bytes(data[i..i + 4].try_into().unwrap()) as usize;
        let f = data[i + 12..i + 12 + n].to_vec();
        let b = f[0];
        let profile = ((b >> 5) & 1) | (((b >> 4) & 1) << 1);
        let shift = if profile == 3 { 1 } else { 0 };
        let show_existing = (b >> (3 - shift)) & 1;
        let key = show_existing == 0 && (b >> (2 - shift)) & 1 == 0;
        out.push((f, key));
        i += 12 + n;
    }
    out
}

fn h26x(hevc: bool) -> (Vec<Vec<u8>>, Vec<u8>) {
    let es = tmp(if hevc { "in.hevc" } else { "in.h264" });
    let src = "testsrc2=s=320x240:r=30:d=2";
    if hevc {
        ffmpeg(&[
            "-f",
            "lavfi",
            "-i",
            src,
            "-c:v",
            "libx265",
            "-pix_fmt",
            "yuv420p",
            "-x265-params",
            "aud=1:bframes=0:keyint=15:log-level=error",
            "-f",
            "hevc",
            es.to_str().unwrap(),
        ]);
    } else {
        ffmpeg(&[
            "-f",
            "lavfi",
            "-i",
            src,
            "-c:v",
            "libx264",
            "-pix_fmt",
            "yuv420p",
            "-bf",
            "0",
            "-g",
            "15",
            "-x264-params",
            "aud=1",
            "-f",
            "h264",
            es.to_str().unwrap(),
        ]);
    }
    let data = std::fs::read(&es).unwrap();
    let aus = access_units(&data, hevc);
    let sets = nal::parameter_sets(&[&data], hevc);
    let cfg = if hevc {
        nal::hvcc(&sets)
    } else {
        nal::avcc(&sets)
    }
    .unwrap();
    (aus, cfg)
}

fn aac() -> (Vec<u8>, Vec<Vec<u8>>) {
    let es = tmp("in.aac");
    ffmpeg(&[
        "-f",
        "lavfi",
        "-i",
        "sine=f=440:d=2:r=48000",
        "-ac",
        "2",
        "-c:a",
        "aac",
        "-f",
        "adts",
        es.to_str().unwrap(),
    ]);
    adts(&std::fs::read(&es).unwrap())
}

#[test]
fn mov_and_mp4_with_h264_hevc_and_aac() {
    if !have_ffmpeg() {
        eprintln!("ffmpeg not installed: skipped");
        return;
    }
    let (asc, audio) = aac();
    for (hevc, quicktime) in [(false, true), (true, true), (false, false)] {
        let (aus, cfg) = h26x(hevc);
        let path = tmp(&format!(
            "out-{hevc}-{quicktime}.{}",
            if quicktime { "mov" } else { "mp4" }
        ));
        let file = std::fs::File::create(&path).unwrap();
        let codec = if hevc {
            MovCodec::Hevc(cfg)
        } else {
            MovCodec::Avc(cfg)
        };
        let mut w = MovWriter::new(
            std::io::BufWriter::new(file),
            quicktime,
            vec![
                MovTrack {
                    codec,
                    width: 320,
                    height: 240,
                    rate: 0,
                    channels: 0,
                },
                MovTrack {
                    codec: MovCodec::Aac(asc.clone()),
                    width: 0,
                    height: 0,
                    rate: 48000,
                    channels: 2,
                },
            ],
        )
        .unwrap();
        // Interleave by time, as the exporter does.
        let (mut v, mut a) = (0usize, 0usize);
        while v < aus.len() || a < audio.len() {
            let tv = v as i64 * 1_000_000 / 30;
            let ta = a as i64 * 1024 * 1_000_000 / 48000;
            if v < aus.len() && (a >= audio.len() || tv <= ta) {
                let key = nal::is_keyframe(&aus[v], hevc);
                w.write(0, tv, 33_333, key, &nal::to_length_prefixed(&aus[v], hevc))
                    .unwrap();
                v += 1;
            } else {
                w.write(1, ta, 21_333, true, &audio[a]).unwrap();
                a += 1;
            }
        }
        w.finish().unwrap();
        let streams = probe(&path);
        let codec = if hevc { "hevc" } else { "h264" };
        assert_eq!(streams[0], (codec.to_owned(), 60, 320, 240), "{path:?}");
        assert_eq!(streams[1].0, "aac");
        assert_eq!(streams[1].1, audio.len() as u64);
        decodes_cleanly(&path);
    }
}

#[test]
fn mkv_with_h264_and_aac() {
    if !have_ffmpeg() {
        eprintln!("ffmpeg not installed: skipped");
        return;
    }
    let (aus, cfg) = h26x(false);
    let (asc, audio) = aac();
    let path = tmp("out.mkv");
    let mut w = MkvWriter::new(
        std::io::BufWriter::new(std::fs::File::create(&path).unwrap()),
        false,
        vec![
            Track {
                kind: TrackKind::Video {
                    width: 320,
                    height: 240,
                    alpha: false,
                },
                codec: "V_MPEG4/ISO/AVC".into(),
                private: Some(cfg),
                codec_delay_ns: 0,
            },
            Track {
                kind: TrackKind::Audio {
                    rate: 48000,
                    channels: 2,
                },
                codec: "A_AAC".into(),
                private: Some(asc),
                codec_delay_ns: 0,
            },
        ],
    )
    .unwrap();
    let (mut v, mut a) = (0usize, 0usize);
    while v < aus.len() || a < audio.len() {
        let tv = v as i64 * 1_000_000 / 30;
        let ta = a as i64 * 1024 * 1_000_000 / 48000;
        if v < aus.len() && (a >= audio.len() || tv <= ta) {
            let key = nal::is_keyframe(&aus[v], false);
            w.write(
                0,
                tv,
                33_333,
                key,
                &nal::to_length_prefixed(&aus[v], false),
                None,
            )
            .unwrap();
            v += 1;
        } else {
            w.write(1, ta, 21_333, true, &audio[a], None).unwrap();
            a += 1;
        }
    }
    w.finish().unwrap();
    let streams = probe(&path);
    assert_eq!(streams[0], ("h264".to_owned(), 60, 320, 240));
    assert_eq!(streams[1].1, audio.len() as u64);
    decodes_cleanly(&path);
}

#[test]
fn webm_vp9_with_alpha() {
    if !have_ffmpeg() {
        eprintln!("ffmpeg not installed: skipped");
        return;
    }
    // Colour and alpha planes as two VP9 streams, as the exporter encodes them.
    let src = "testsrc2=s=160x120:r=30:d=1,format=yuva420p,geq=lum='lum(X,Y)':cb='cb(X,Y)':cr='cr(X,Y)':a='X*255/W'";
    let (color, alpha) = (tmp("color.ivf"), tmp("alpha.ivf"));
    ffmpeg(&[
        "-f",
        "lavfi",
        "-i",
        src,
        "-vf",
        "format=yuv420p",
        "-c:v",
        "libvpx-vp9",
        "-g",
        "15",
        "-f",
        "ivf",
        color.to_str().unwrap(),
    ]);
    ffmpeg(&[
        "-f",
        "lavfi",
        "-i",
        src,
        "-vf",
        "alphaextract,format=yuv420p",
        "-c:v",
        "libvpx-vp9",
        "-g",
        "15",
        "-f",
        "ivf",
        alpha.to_str().unwrap(),
    ]);
    let (c, a) = (
        ivf(&std::fs::read(&color).unwrap()),
        ivf(&std::fs::read(&alpha).unwrap()),
    );
    assert_eq!(c.len(), a.len());
    let path = tmp("alpha.webm");
    let mut w = MkvWriter::new(
        std::io::BufWriter::new(std::fs::File::create(&path).unwrap()),
        true,
        vec![Track {
            kind: TrackKind::Video {
                width: 160,
                height: 120,
                alpha: true,
            },
            codec: "V_VP9".into(),
            private: None,
            codec_delay_ns: 0,
        }],
    )
    .unwrap();
    for (i, ((cf, key), (af, _))) in c.iter().zip(&a).enumerate() {
        w.write(0, i as i64 * 1_000_000 / 30, 33_333, *key, cf, Some(af))
            .unwrap();
    }
    w.finish().unwrap();
    assert_eq!(probe(&path)[0], ("vp9".to_owned(), 30, 160, 120));
    // libvpx reads the alpha additions: the left edge is transparent, the right opaque.
    let o = Command::new("ffmpeg")
        .args(["-v", "error", "-c:v", "libvpx-vp9", "-i"])
        .arg(&path)
        .args(["-frames:v", "1", "-pix_fmt", "rgba", "-f", "rawvideo", "-"])
        .output()
        .unwrap();
    assert!(o.status.success(), "{}", String::from_utf8_lossy(&o.stderr));
    let px = o.stdout;
    let row = 60 * 160 * 4;
    assert!(px[row + 3] < 30, "left alpha {}", px[row + 3]);
    assert!(
        px[row + 159 * 4 + 3] > 220,
        "right alpha {}",
        px[row + 159 * 4 + 3]
    );
}
