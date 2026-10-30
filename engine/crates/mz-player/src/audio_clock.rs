//! Converts the audio device's presentation timestamps into timeline time (the master clock).

use mz_audio::RATE;

/// One hardware timestamp: the stream frame being presented at a monotonic time.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct DeviceTimestamp {
    pub frame_position: i64,
    pub time_ns: i64,
}

/// Timeline position of what the listener hears right now.
///
/// `start_frame` is the timeline frame (at [`RATE`]) that was written as stream frame 0 when
/// playback started; `ts` is the latest device timestamp; `now_ns` is the current monotonic time.
pub fn heard_timeline_ms(start_frame: i64, ts: DeviceTimestamp, now_ns: i64) -> f64 {
    let since = (now_ns - ts.time_ns).max(0) as f64 * RATE as f64 / 1e9;
    let frame = start_frame as f64 + ts.frame_position as f64 + since;
    frame * 1000.0 / RATE as f64
}

/// Picks the master clock: the timestamp clock (`heard`), unless the frames the device has
/// read (`written`, which always trails what is heard) are more than 250 ms ahead of it. That
/// happens only when the device's timestamps stop advancing, as some devices do. Returns the
/// time and whether the timestamp clock was used.
pub fn choose_clock(heard: Option<f64>, written: f64) -> (f64, bool) {
    match heard {
        Some(h) if written - h <= 250.0 => (h, true),
        _ => (written, false),
    }
}

/// Keeps the clock moving when the audio device stops consuming frames (some devices never
/// start the stream): after 250 ms without the audio clock advancing, time runs on from its last
/// value at wall-clock speed, 250 ms behind, so the picture never freezes.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct StallGuard {
    last_ms: f64,
    last_change_ns: i64,
}

impl StallGuard {
    pub const LIMIT_MS: f64 = 250.0;

    pub fn new(from_ms: f64, now_ns: i64) -> Self {
        Self {
            last_ms: from_ms,
            last_change_ns: now_ns,
        }
    }

    /// The time to show for an audio clock reading `audio_ms`, and whether it was stalled.
    pub fn check(&mut self, audio_ms: f64, now_ns: i64) -> (f64, bool) {
        if audio_ms > self.last_ms + 0.5 {
            self.last_ms = audio_ms;
            self.last_change_ns = now_ns;
            return (audio_ms, false);
        }
        let idle = (now_ns - self.last_change_ns) as f64 / 1e6;
        if idle > Self::LIMIT_MS {
            (self.last_ms + idle - Self::LIMIT_MS, true)
        } else {
            (audio_ms.max(self.last_ms), false)
        }
    }
}

/// Fallback when no timestamp is available yet: frames handed to the device minus its buffering.
pub fn written_timeline_ms(
    start_frame: i64,
    frames_read_by_device: i64,
    buffered_frames: i64,
) -> f64 {
    (start_frame + (frames_read_by_device - buffered_frames).max(0)) as f64 * 1000.0 / RATE as f64
}

/// The next block for a looping project: where on the timeline to render and how many frames,
/// so a block never runs past the loop point. `next` counts frames since playback started and
/// keeps growing; `loop_frames` is the project length (0 = no loop).
pub fn looped_block(next: i64, loop_frames: i64, block: usize) -> (i64, usize) {
    if loop_frames <= 0 {
        return (next, block);
    }
    let pos = next.rem_euclid(loop_frames);
    (pos, block.min((loop_frames - pos) as usize))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn frozen_timestamps_give_way_to_frames_read() {
        // Normal: the heard clock leads the frames read by the device buffer.
        assert_eq!(choose_clock(Some(1060.0), 1000.0), (1060.0, true));
        // Slow timestamp updates (emulators): a small lag is still the timestamp clock.
        assert_eq!(choose_clock(Some(900.0), 1100.0), (900.0, true));
        // Frozen timestamps: the device keeps reading frames.
        assert_eq!(choose_clock(Some(20.0), 3000.0), (3000.0, false));
        assert_eq!(choose_clock(None, 500.0), (500.0, false));
    }

    #[test]
    fn a_stalled_audio_clock_runs_on_at_wall_speed() {
        let ms = 1_000_000;
        let mut g = StallGuard::new(0.0, 0);
        // Moving audio is followed as is.
        assert_eq!(g.check(10.0, 10 * ms), (10.0, false));
        // Briefly still: hold the last value.
        assert_eq!(g.check(10.0, 200 * ms), (10.0, false));
        // Still for longer than the limit: carry on smoothly from the last value.
        assert_eq!(g.check(10.0, 300 * ms), (50.0, true));
        assert_eq!(g.check(10.0, 1300 * ms), (1050.0, true));
        // A device that never starts still advances from the start.
        let mut g = StallGuard::new(2000.0, 0);
        assert_eq!(g.check(2000.0, 1250 * ms), (3000.0, true));
    }

    #[test]
    fn blocks_stop_at_the_loop_point_and_carry_on_from_zero() {
        assert_eq!(looped_block(100, 0, 480), (100, 480));
        assert_eq!(looped_block(1000, 48_000, 480), (1000, 480));
        assert_eq!(looped_block(47_800, 48_000, 480), (47_800, 200));
        assert_eq!(looped_block(48_000, 48_000, 480), (0, 480));
        assert_eq!(looped_block(96_100, 48_000, 480), (100, 480));
    }

    #[test]
    fn extrapolates_from_the_timestamp() {
        let ts = DeviceTimestamp {
            frame_position: 48_000,
            time_ns: 1_000_000_000,
        };
        // Started at timeline 2 s; device presented 1 s of audio at t=1 s; 10 ms later we hear 3.01 s.
        let ms = heard_timeline_ms(96_000, ts, 1_010_000_000);
        assert!((ms - 3010.0).abs() < 1e-6, "{ms}");
        // Stale "now" before the timestamp never runs backwards.
        assert_eq!(heard_timeline_ms(0, ts, 0), 1000.0);
        assert_eq!(written_timeline_ms(0, 4800, 9600), 0.0);
        assert_eq!(written_timeline_ms(48_000, 9600, 4800), 1100.0);
    }
}
