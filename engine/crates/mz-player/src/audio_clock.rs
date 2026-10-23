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

/// Fallback when no timestamp is available yet: frames handed to the device minus its buffering.
pub fn written_timeline_ms(
    start_frame: i64,
    frames_read_by_device: i64,
    buffered_frames: i64,
) -> f64 {
    (start_frame + (frames_read_by_device - buffered_frames).max(0)) as f64 * 1000.0 / RATE as f64
}

#[cfg(test)]
mod tests {
    use super::*;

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
