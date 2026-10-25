//! The export journal end to end on the host: real H.264 and AAC streams (from FFmpeg) are
//! journaled as the Android encoders would, the run is "killed" half way and resumed from the
//! last key frame, and the journal is muxed into MP4 and MKV that FFmpeg reads frame for frame.
//! Skipped when FFmpeg is not installed.

use std::path::{Path, PathBuf};
use std::process::Command;

use mz_encode::nal;
use mz_export::journal::{self, JournalWriter, RecordKind, TrackFormat, FLAG_KEY_FRAME};
use mz_export::remux::mux_journal;
use mz_export::Container;

fn tmp(name: &str) -> PathBuf {
    let d = std::env::temp_dir().join("mz-journal-remux");
    std::fs::create_dir_all(&d).unwrap();
    d.join(name)
}

fn ffmpeg(args: &[&str]) -> bool {
    Command::new("ffmpeg")
        .args(["-v", "error", "-y"])
        .args(args)
        .status()
        .is_ok_and(|s| s.success())
}

fn video_frames(path: &Path) -> u64 {
    let o = Command::new("ffprobe")
        .args(["-v", "error", "-count_frames", "-select_streams", "v:0"])
        .args(["-show_entries", "stream=nb_read_frames", "-of", "csv=p=0"])
        .arg(path)
        .output()
        .unwrap();
    String::from_utf8_lossy(&o.stdout)
        .trim()
        .parse()
        .unwrap_or(0)
}

fn decodes_cleanly(path: &Path) -> bool {
    let o = Command::new("ffmpeg")
        .args(["-v", "error", "-i"])
        .arg(path)
        .args(["-f", "null", "-"])
        .output()
        .unwrap();
    o.status.success() && o.stderr.is_empty()
}

#[test]
fn killed_export_resumes_and_muxes() {
    let (h264, aac) = (tmp("in.h264"), tmp("in.aac"));
    if !ffmpeg(&[
        "-f",
        "lavfi",
        "-i",
        "testsrc2=s=160x120:r=30:d=2",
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
        h264.to_str().unwrap(),
    ]) || !ffmpeg(&[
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
        aac.to_str().unwrap(),
    ]) {
        eprintln!("ffmpeg not installed: skipped");
        return;
    }
    // Access units (split at AUDs) and AAC frames (ADTS headers stripped).
    let es = std::fs::read(&h264).unwrap();
    let mut aus: Vec<Vec<u8>> = Vec::new();
    for n in nal::split_annexb(&es) {
        if nal::nal_type(n, false) == 9 || aus.is_empty() {
            aus.push(Vec::new());
        }
        let au = aus.last_mut().unwrap();
        au.extend_from_slice(&[0, 0, 0, 1]);
        au.extend_from_slice(n);
    }
    let a = std::fs::read(&aac).unwrap();
    let (mut frames, mut i) = (Vec::new(), 0);
    let mut asc = Vec::new();
    while i + 7 <= a.len() {
        let h = &a[i..i + 7];
        let len = (((h[3] & 3) as usize) << 11) | ((h[4] as usize) << 3) | (h[5] as usize >> 5);
        if asc.is_empty() {
            let v: u16 =
                (((h[2] >> 6) as u16 + 1) << 11) | ((((h[2] >> 2) & 0xF) as u16) << 7) | (2 << 3);
            asc = v.to_be_bytes().to_vec();
        }
        frames.push(a[i + 7..i + len].to_vec());
        i += len;
    }
    let formats = [
        TrackFormat {
            track: 0,
            mime: "video/avc".into(),
            csd: vec![es[..64].to_vec()],
            width: 160,
            height: 120,
            rate: 0,
            channels: 0,
        },
        TrackFormat {
            track: 1,
            mime: "audio/mp4a-latm".into(),
            csd: vec![asc],
            width: 0,
            height: 0,
            rate: 48000,
            channels: 2,
        },
    ];
    // Like the exporter: audio about 200 ms ahead of video.
    let write =
        |w: &mut JournalWriter, from_video: usize, until_video: usize, audio_from_us: i64| {
            let mut a = frames
                .iter()
                .enumerate()
                .skip_while(|(k, _)| (*k as i64) * 21_333 < audio_from_us)
                .peekable();
            for (v, au) in aus.iter().enumerate().take(until_video).skip(from_video) {
                let tv = v as i64 * 33_333;
                while let Some((k, f)) = a.peek() {
                    let ta = *k as i64 * 21_333;
                    if ta > tv + 200_000 {
                        break;
                    }
                    w.append(RecordKind::Audio, 0, ta, f).unwrap();
                    a.next();
                }
                let key = if nal::is_keyframe(au, false) {
                    FLAG_KEY_FRAME
                } else {
                    0
                };
                w.append(RecordKind::Video, key, tv, au).unwrap();
            }
            if until_video == aus.len() {
                for (k, f) in a {
                    w.append(RecordKind::Audio, 0, k as i64 * 21_333, f)
                        .unwrap();
                }
            }
        };
    let j = tmp("out.mp4.mzj");
    let key = 0xC0FFEE;
    let mut w = JournalWriter::create(&j, key).unwrap();
    for f in &formats {
        w.format(f).unwrap();
    }
    // Killed after 40 of 60 frames.
    write(&mut w, 0, 40, 0);
    w.finish().unwrap();
    let recs = journal::read(&j, key).unwrap().unwrap();
    let rp = journal::resume_point(&recs).unwrap();
    assert_eq!(
        rp.video_pts_us,
        30 * 33_333,
        "frames 0, 15 and 30 are key frames"
    );
    let resume_frame = (rp.video_pts_us / 33_333) as usize;
    let audio_from = rp.last_audio_pts_us.unwrap() + 21_333;
    let mut w = JournalWriter::resume(&j, rp.keep).unwrap();
    for f in &formats {
        w.format(f).unwrap();
    }
    write(&mut w, resume_frame, aus.len(), audio_from);
    w.finish().unwrap();

    for (container, name) in [(Container::Mp4, "out.mp4"), (Container::Mkv, "out.mkv")] {
        let out = tmp(name);
        mux_journal(&j, key, container, &out, [33_333, 21_333], false).unwrap();
        assert_eq!(video_frames(&out), 60, "{name}: every frame exactly once");
        assert!(decodes_cleanly(&out), "{name}");
    }

    // Cancelling while the journal is muxed stops it.
    struct Cancelled;
    impl mz_export::report::Sink for Cancelled {
        fn stage(&mut self, _: mz_export::report::Stage) {}
        fn bytes(&mut self, _: u64) {}
        fn cancelled(&mut self) -> bool {
            true
        }
    }
    let out = tmp("cancelled.mp4");
    let r = mz_export::report::with_sink(Box::new(Cancelled), || {
        mux_journal(&j, key, Container::Mp4, &out, [33_333, 21_333], false)
    });
    assert_eq!(r.unwrap_err().to_string(), "cancelled");
}
