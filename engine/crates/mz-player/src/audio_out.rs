//! Preview audio output on Android: an AAudio low-latency stream whose callback only copies from
//! a lock-free ring; a producer thread renders mixer blocks ahead into the ring. The stream's
//! timestamps are the master clock (spec 12 §7.3).

use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, AtomicI64, AtomicU32, Ordering};
use std::sync::{Arc, Mutex};
use std::thread::JoinHandle;
use std::time::Duration;

use mz_audio::mixer::Mixer;
use mz_audio::pcmfile::PcmFile;
use mz_audio::source::PcmFileProvider;
use mz_audio::{CHANNELS, RATE};
use mz_model::{Document, Id};
use ndk::audio::{
    AudioCallbackResult, AudioDirection, AudioFormat, AudioPerformanceMode, AudioSharingMode,
    AudioStream, AudioStreamBuilder, Clockid,
};

use crate::audio_clock::{
    choose_clock, heard_timeline_ms, looped_block, written_timeline_ms, DeviceTimestamp, StallGuard,
};

/// Frames the producer keeps queued ahead of the device (≈ 60 ms).
const AHEAD: usize = 2880;
const BLOCK: usize = 480;

struct Shared {
    start_frame: AtomicI64,
    running: AtomicBool,
    underruns: AtomicU32,
    /// The device went away (headphones unplugged, route change): the stream is dead.
    lost: AtomicBool,
}

pub struct AudioOut {
    stream: AudioStream,
    shared: Arc<Shared>,
    producer: Option<JoinHandle<()>>,
    /// Which clock the last [`AudioOut::now_ms`] used (for diagnostics).
    source: Mutex<&'static str>,
    guard: Mutex<StallGuard>,
}

// `c_long` is already `i64` on 64-bit targets; the conversion is for 32-bit ones.
#[allow(clippy::useless_conversion)]
fn monotonic_ns() -> i64 {
    let mut ts = libc_timespec {
        tv_sec: 0,
        tv_nsec: 0,
    };
    unsafe { clock_gettime(1, &mut ts) };
    i64::from(ts.tv_sec) * 1_000_000_000 + i64::from(ts.tv_nsec)
}

/// Bionic's `timespec`: `time_t` and `long` are both C `long`, 32 bits on armeabi-v7a, so
/// fixed 64-bit fields there read seconds and nanoseconds as one garbled number.
#[repr(C)]
struct libc_timespec {
    tv_sec: std::ffi::c_long,
    tv_nsec: std::ffi::c_long,
}

extern "C" {
    fn clock_gettime(clk: i32, ts: *mut libc_timespec) -> i32;
}

/// Renders mixer blocks into the ring while it has room. Playback loops, so past the project's
/// end the stream simply carries on from its start: the stream (and the clock it gives) keeps
/// running through the loop instead of being reopened with a gap.
fn fill(
    doc: &Document,
    tx: &mut rtrb::Producer<f32>,
    mixer: &mut Mixer,
    next: &mut i64,
    block: &mut [f32],
    provider: &mut PcmFileProvider,
) {
    let loop_frames = doc.root.duration.max(1) * RATE as i64 / 1000;
    while tx.slots() >= BLOCK * CHANNELS {
        let (at, n) = looped_block(*next, loop_frames, BLOCK);
        let part = &mut block[..n * CHANNELS];
        mixer.render(doc, at, part, provider);
        if let Ok(chunk) = tx.write_chunk_uninit(n * CHANNELS) {
            chunk.fill_from_iter(part.iter().copied());
        }
        *next += n as i64;
    }
}

impl AudioOut {
    /// Starts playing `doc` from timeline time `from_ms`, reading audio from the given PCM caches.
    pub fn start(
        doc: Arc<Document>,
        sources: &HashMap<Id, PathBuf>,
        from_ms: f64,
    ) -> Result<AudioOut, String> {
        // A cache that cannot be read (cleared, half written) silences only its own clips.
        let mut provider = PcmFileProvider::default();
        for (id, p) in sources {
            if let Ok(f) = PcmFile::open(p) {
                provider.files.insert(*id, f);
            }
        }
        let (mut tx, mut rx) = rtrb::RingBuffer::<f32>::new(AHEAD * CHANNELS * 2);
        let start_frame = (from_ms * RATE as f64 / 1000.0).round() as i64;
        let shared = Arc::new(Shared {
            start_frame: AtomicI64::new(start_frame),
            running: AtomicBool::new(true),
            underruns: AtomicU32::new(0),
            lost: AtomicBool::new(false),
        });
        let cb_shared = shared.clone();
        let err_shared = shared.clone();
        let stream = AudioStreamBuilder::new()
            .map_err(|e| format!("AAudio builder: {e:?}"))?
            .direction(AudioDirection::Output)
            .format(AudioFormat::PCM_Float)
            .channel_count(CHANNELS as i32)
            .sample_rate(RATE as i32)
            .performance_mode(AudioPerformanceMode::LowLatency)
            .sharing_mode(AudioSharingMode::Shared)
            .data_callback(Box::new(
                move |_s: &AudioStream, data: *mut std::ffi::c_void, frames: i32| {
                    let out = unsafe {
                        std::slice::from_raw_parts_mut(data as *mut f32, frames as usize * CHANNELS)
                    };
                    let mut filled = 0;
                    if let Ok(chunk) = rx.read_chunk(out.len().min(rx.slots())) {
                        let (a, b) = chunk.as_slices();
                        out[..a.len()].copy_from_slice(a);
                        out[a.len()..a.len() + b.len()].copy_from_slice(b);
                        filled = a.len() + b.len();
                        chunk.commit_all();
                    }
                    if filled < out.len() {
                        out[filled..].fill(0.0);
                        if cb_shared.running.load(Ordering::Relaxed) {
                            cb_shared.underruns.fetch_add(1, Ordering::Relaxed);
                        }
                    }
                    AudioCallbackResult::Continue
                },
            ))
            .error_callback(Box::new(move |_s: &AudioStream, _e| {
                err_shared.lost.store(true, Ordering::Relaxed);
            }))
            .open_stream()
            .map_err(|e| format!("AAudio open: {e:?}"))?;
        // Pre-fill before starting so the first callback has audio.
        let mut mixer = Mixer::new();
        let mut next = start_frame;
        let mut block = vec![0.0f32; BLOCK * CHANNELS];
        fill(
            &doc,
            &mut tx,
            &mut mixer,
            &mut next,
            &mut block,
            &mut provider,
        );
        stream
            .request_start()
            .map_err(|e| format!("AAudio start: {e:?}"))?;
        let th_shared = shared.clone();
        let producer = std::thread::Builder::new()
            .name("mz-audio".into())
            .spawn(move || {
                while th_shared.running.load(Ordering::Relaxed) {
                    fill(
                        &doc,
                        &mut tx,
                        &mut mixer,
                        &mut next,
                        &mut block,
                        &mut provider,
                    );
                    std::thread::sleep(Duration::from_millis(5));
                }
            })
            .map_err(|e| e.to_string())?;
        Ok(AudioOut {
            stream,
            shared,
            producer: Some(producer),
            source: Mutex::new("none"),
            guard: Mutex::new(StallGuard::new(from_ms, monotonic_ns())),
        })
    }

    /// Timeline time (ms) of the sample the listener hears now.
    pub fn now_ms(&self) -> f64 {
        let start = self.shared.start_frame.load(Ordering::Relaxed);
        let heard = self.stream.timestamp(Clockid::Monotonic).ok().map(|t| {
            let ts = DeviceTimestamp {
                frame_position: t.frame_position,
                time_ns: t.time_nanoseconds,
            };
            heard_timeline_ms(start, ts, monotonic_ns())
        });
        let written = written_timeline_ms(
            start,
            self.stream.frames_read(),
            self.stream.buffer_size_in_frames() as i64,
        );
        let (ms, from_timestamp) = choose_clock(heard, written);
        let (ms, stalled) = self
            .guard
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .check(ms, monotonic_ns());
        self.set_source(if stalled {
            "wall"
        } else if from_timestamp {
            "timestamp"
        } else {
            "written"
        });
        ms
    }

    fn set_source(&self, s: &'static str) {
        *self.source.lock().unwrap_or_else(|e| e.into_inner()) = s;
    }

    /// The clock the last reading came from: "timestamp", "written" or "wall".
    pub fn clock_source(&self) -> &'static str {
        *self.source.lock().unwrap_or_else(|e| e.into_inner())
    }

    /// Whether the stream died and has to be opened again.
    pub fn lost(&self) -> bool {
        self.shared.lost.load(Ordering::Relaxed)
    }

    pub fn underruns(&self) -> u32 {
        self.shared.underruns.load(Ordering::Relaxed)
    }
}

impl Drop for AudioOut {
    fn drop(&mut self) {
        self.shared.running.store(false, Ordering::Relaxed);
        let _ = self.stream.request_stop();
        if let Some(t) = self.producer.take() {
            let _ = t.join();
        }
    }
}

/// Media id → decoded PCM cache paths, shared with the render thread.
pub type AudioSources = Arc<Mutex<HashMap<Id, PathBuf>>>;
