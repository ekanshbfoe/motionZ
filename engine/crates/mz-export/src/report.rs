//! Live telemetry for the export screen: which stage an export is in and how many bytes it has
//! written so far (P15 "Render Bay"). It travels beside the `progress(done, total)` callbacks
//! instead of through them, so every exporter keeps its signature: the caller installs a sink for
//! the exporting thread with [`with_sink`], and exporters report to it.

use std::cell::RefCell;
use std::io::{self, Write};
use std::path::Path;

/// What an export is doing, in order. Not every export passes every stage.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Stage {
    /// Rendering frames (and feeding encoders as it goes).
    Render,
    /// Draining the video encoder after the last frame.
    Encode,
    /// Finishing the audio track.
    Audio,
    /// Writing the container or file trailer.
    Package,
    /// Checking the written file.
    Verify,
}

impl Stage {
    pub fn name(self) -> &'static str {
        match self {
            Stage::Render => "render",
            Stage::Encode => "encode",
            Stage::Audio => "audio",
            Stage::Package => "package",
            Stage::Verify => "verify",
        }
    }
}

/// Receives an export's telemetry.
pub trait Sink {
    fn stage(&mut self, stage: Stage);
    /// Bytes written to the output (or its journal) so far.
    fn bytes(&mut self, bytes: u64);
    /// The tallest preview of the current frame wanted right now, if any. Exporters ask once per
    /// frame; the sink decides how often to say yes (the screen wants a few per second, and none
    /// in Turbo mode).
    fn preview_due(&mut self) -> Option<u32> {
        None
    }
    /// A small top-down RGBA8 copy of frame `frame` (1-based).
    fn preview(&mut self, _frame: u32, _width: u32, _height: u32, _rgba: Vec<u8>) {}
    /// Whether the user cancelled. Rendering checks through its progress callback; the stages
    /// after it (draining the encoders, muxing, verifying) ask here.
    fn cancelled(&mut self) -> bool {
        false
    }
}

thread_local! {
    static SINK: RefCell<Option<Box<dyn Sink>>> = const { RefCell::new(None) };
}

/// Runs `f` (an export) with `sink` receiving its telemetry on this thread.
pub fn with_sink<R>(sink: Box<dyn Sink>, f: impl FnOnce() -> R) -> R {
    let old = SINK.with(|s| s.borrow_mut().replace(sink));
    let r = f();
    SINK.with(|s| *s.borrow_mut() = old);
    r
}

pub(crate) fn stage(stage: Stage) {
    SINK.with(|s| {
        if let Some(s) = s.borrow_mut().as_mut() {
            s.stage(stage)
        }
    });
}

pub(crate) fn bytes(bytes: u64) {
    SINK.with(|s| {
        if let Some(s) = s.borrow_mut().as_mut() {
            s.bytes(bytes)
        }
    });
}

/// Fails with "cancelled" once the user cancelled (see [`Sink::cancelled`]).
pub(crate) fn check_cancel() -> Result<(), crate::ExportError> {
    if SINK.with(|s| s.borrow_mut().as_mut().is_some_and(|s| s.cancelled())) {
        Err(crate::ExportError("cancelled".into()))
    } else {
        Ok(())
    }
}

pub(crate) fn preview_due() -> Option<u32> {
    SINK.with(|s| s.borrow_mut().as_mut().and_then(|s| s.preview_due()))
}

pub(crate) fn preview(frame: u32, width: u32, height: u32, rgba: Vec<u8>) {
    SINK.with(|s| {
        if let Some(s) = s.borrow_mut().as_mut() {
            s.preview(frame, width, height, rgba)
        }
    });
}

/// The size of a `w`×`h` frame scaled down to at most `max_h` tall (never up).
pub fn fit(w: u32, h: u32, max_h: u32) -> (u32, u32) {
    if h <= max_h {
        return (w.max(1), h.max(1));
    }
    let k = max_h as f64 / h as f64;
    (((w as f64 * k).round() as u32).max(1), max_h.max(1))
}

/// `px` (`w`×`h` RGBA8) averaged down to [`fit`]`(w, h, max_h)`.
pub fn shrink(px: &[u8], w: u32, h: u32, max_h: u32) -> (u32, u32, Vec<u8>) {
    let (sw, sh) = fit(w, h, max_h);
    let mut out = Vec::with_capacity((sw * sh * 4) as usize);
    for y in 0..sh {
        let (y0, y1) = (y * h / sh, ((y + 1) * h / sh).max(y * h / sh + 1));
        for x in 0..sw {
            let (x0, x1) = (x * w / sw, ((x + 1) * w / sw).max(x * w / sw + 1));
            let mut acc = [0u32; 4];
            for yy in y0..y1 {
                for xx in x0..x1 {
                    let i = ((yy * w + xx) * 4) as usize;
                    for c in 0..4 {
                        acc[c] += px[i + c] as u32;
                    }
                }
            }
            let n = (y1 - y0) * (x1 - x0);
            out.extend(acc.map(|v| (v / n) as u8));
        }
    }
    (sw, sh, out)
}

/// A writer that counts what passes through it and reports the count.
pub(crate) struct Counted<W> {
    inner: W,
    /// Where the next write lands, and the file's length so far.
    pos: u64,
    len: u64,
}

impl<W> Counted<W> {
    pub(crate) fn new(inner: W) -> Self {
        Counted {
            inner,
            pos: 0,
            len: 0,
        }
    }
}

impl<W: Write> Write for Counted<W> {
    fn write(&mut self, buf: &[u8]) -> io::Result<usize> {
        let n = self.inner.write(buf)?;
        self.pos += n as u64;
        if self.pos > self.len {
            self.len = self.pos;
            bytes(self.len);
        }
        Ok(n)
    }

    fn flush(&mut self) -> io::Result<()> {
        self.inner.flush()
    }
}

impl<W: io::Seek> io::Seek for Counted<W> {
    /// Headers patched at the end overwrite bytes already counted.
    fn seek(&mut self, pos: io::SeekFrom) -> io::Result<u64> {
        self.pos = self.inner.seek(pos)?;
        Ok(self.pos)
    }
}

/// The verify stage: the file exists, is not empty and starts like its format should (`magic`
/// at `offset`). A cheap check that catches truncated or misnamed output.
/// Where an export is written until it is complete: a killed export must never leave a
/// truncated file under the final name.
pub(crate) fn part_path(out: &Path) -> std::path::PathBuf {
    let mut p = out.as_os_str().to_owned();
    p.push(".part");
    p.into()
}

/// Moves a verified `.part` file to its final name, or removes it when the export failed.
pub(crate) fn finish_part<T>(
    part: &Path,
    out: &Path,
    result: Result<T, crate::ExportError>,
) -> Result<T, crate::ExportError> {
    match result {
        Ok(v) => {
            std::fs::rename(part, out)?;
            Ok(v)
        }
        Err(e) => {
            let _ = std::fs::remove_file(part);
            Err(e)
        }
    }
}

pub(crate) fn verify(path: &Path, offset: usize, magic: &[u8]) -> Result<(), crate::ExportError> {
    stage(Stage::Verify);
    let mut head = vec![0u8; offset + magic.len()];
    let ok = std::fs::File::open(path)
        .and_then(|mut f| io::Read::read_exact(&mut f, &mut head))
        .is_ok()
        && head[offset..] == *magic;
    if ok {
        Ok(())
    } else {
        Err(crate::ExportError(format!(
            "verify: {} is not a complete file",
            path.display()
        )))
    }
}

/// [`verify`] for a video or audio container.
#[cfg_attr(not(target_os = "android"), allow(dead_code))]
pub(crate) fn verify_container(
    path: &Path,
    container: crate::Container,
) -> Result<(), crate::ExportError> {
    match container {
        crate::Container::Mp4 | crate::Container::Mov => verify(path, 4, b"ftyp"),
        crate::Container::Mkv | crate::Container::Webm => {
            verify(path, 0, &[0x1a, 0x45, 0xdf, 0xa3])
        }
    }
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;
    use std::sync::{Arc, Mutex};

    /// Collects telemetry for assertions.
    #[derive(Clone, Default)]
    pub struct Log(pub Arc<Mutex<(Vec<Stage>, u64)>>);

    impl Sink for Log {
        fn stage(&mut self, stage: Stage) {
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
    fn sinks_are_per_thread_and_restored() {
        let log = Log::default();
        with_sink(Box::new(log.clone()), || {
            stage(Stage::Render);
            let mut w = Counted::new(Vec::new());
            w.write_all(b"hello").unwrap();
            std::thread::spawn(|| stage(Stage::Verify)).join().unwrap();
        });
        stage(Stage::Package);
        assert_eq!(*log.0.lock().unwrap(), (vec![Stage::Render], 5));
    }

    #[test]
    fn previews_shrink_by_averaging() {
        assert_eq!(fit(1920, 1080, 270), (480, 270));
        assert_eq!(fit(100, 50, 270), (100, 50), "never scaled up");
        // A 4×2 frame, left half black and right half white, to 2×1.
        let mut px = Vec::new();
        for _ in 0..2 {
            for x in 0..4 {
                let v = if x < 2 { 0 } else { 255 };
                px.extend([v, v, v, 255]);
            }
        }
        assert_eq!(
            shrink(&px, 4, 2, 1),
            (2, 1, vec![0, 0, 0, 255, 255, 255, 255, 255])
        );
    }

    #[test]
    fn verify_checks_the_head() {
        let p = std::env::temp_dir().join(format!("mz-verify-{}", std::process::id()));
        std::fs::write(&p, b"GIF89a....").unwrap();
        assert!(verify(&p, 0, b"GIF8").is_ok());
        assert!(verify(&p, 4, b"WEBP").is_err());
        std::fs::write(&p, b"").unwrap();
        assert!(verify(&p, 0, b"GIF8").is_err());
        std::fs::remove_file(&p).unwrap();
    }
}
