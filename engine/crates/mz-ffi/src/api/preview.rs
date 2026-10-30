//! Preview control from Dart. The surface itself arrives from Kotlin over JNI (see `android.rs`).

use std::sync::Arc;
use std::time::Duration;

use crate::demo::demo_document;
use crate::preview_state;

/// Player state for the UI and test reports.
pub struct PreviewStats {
    pub attached: bool,
    /// Saturates at u32::MAX (Dart sees a plain int).
    pub frames_rendered: u32,
    pub playing: bool,
    pub time_ms: f64,
    pub render_ms_mean: f32,
    pub render_ms_p95: f32,
    pub interval_ms_mean: f32,
    pub interval_ms_p95: f32,
    pub width: u32,
    pub height: u32,
    pub gpu_renderer: String,
    /// Governor's current preview render scale.
    pub preview_scale: f32,
    pub scale_changes: u32,
    pub audio_active: bool,
    pub audio_underruns: u32,
    pub av_offset_ms_mean: f32,
    pub av_offset_ms_p95: f32,
    pub last_error: Option<String>,
    /// Expressions that failed on the last frame: `<element id>: <message>`.
    pub expression_errors: Vec<String>,
}

fn now_ms() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_millis() as i64)
        .unwrap_or(0)
}

/// Loads the built-in animated demo scene into the preview.
#[flutter_rust_bridge::frb(sync)]
pub fn preview_load_demo() {
    preview_state::with(|s| {
        s.document = Some(Arc::new(demo_document(now_ms())));
        preview_state::sync_player(s);
    });
}

/// Loads the A/V sync fixture (flash + beep every second) with its beep track, writing the
/// decoded beeps into `cache_dir`.
pub fn preview_load_av_sync(cache_dir: String, seconds: i64) -> anyhow::Result<()> {
    use mz_audio::pcmfile::PcmWriter;
    let (doc, id) = crate::demo::av_sync_document(mz_time::FrameRate::FPS_30, seconds);
    let path = std::path::Path::new(&cache_dir).join("preview-beeps.pcm");
    let mut w = PcmWriter::create(&path, 48_000, 1)?;
    w.write_f32(&crate::demo::beep_samples(seconds))?;
    w.finish()?;
    let sources = std::collections::HashMap::from([(id, path)]);
    preview_state::with(|s| {
        s.document = Some(Arc::new(doc));
        s.audio_sources = sources;
        preview_state::sync_player(s);
    });
    Ok(())
}

#[flutter_rust_bridge::frb(sync)]
pub fn preview_play() {
    // The audio cache may have been cleared while editing: decode again what went missing.
    let _ = crate::api::project::with_session(|s, cache| {
        crate::api::project::rebuild_missing_audio(s, cache);
        Ok(())
    });
    preview_state::with(|s| {
        s.playing = true;
        if let Some(p) = &s.player {
            let _ = p.play();
        }
    });
}

#[flutter_rust_bridge::frb(sync)]
pub fn preview_pause() {
    preview_state::with(|s| {
        s.playing = false;
        if let Some(p) = &s.player {
            let _ = p.pause();
        }
    });
}

#[flutter_rust_bridge::frb(sync)]
pub fn preview_seek(ms: f64) {
    if !ms.is_finite() {
        return;
    }
    preview_state::with(|s| {
        if let Some(p) = &s.player {
            let _ = p.seek(ms);
        }
    });
}

#[flutter_rust_bridge::frb(sync)]
pub fn preview_stats() -> PreviewStats {
    preview_state::with(|s| {
        let st = s.player.as_ref().map(|p| p.stats()).unwrap_or_default();
        PreviewStats {
            attached: s.player.is_some(),
            frames_rendered: st.frames_rendered.min(u32::MAX as u64) as u32,
            playing: st.playing,
            time_ms: st.time_ms,
            render_ms_mean: st.render_ms_mean,
            render_ms_p95: st.render_ms_p95,
            interval_ms_mean: st.interval_ms_mean,
            interval_ms_p95: st.interval_ms_p95,
            width: st.output.0,
            height: st.output.1,
            gpu_renderer: st.gpu_renderer,
            preview_scale: st.preview_scale,
            scale_changes: st.scale_changes,
            audio_active: st.audio_active,
            audio_underruns: st.audio_underruns,
            av_offset_ms_mean: st.av_offset_ms_mean,
            av_offset_ms_p95: st.av_offset_ms_p95,
            last_error: st.last_error.or_else(|| s.last_error.clone()),
            expression_errors: st.expression_errors,
        }
    })
}

/// RGBA of the pixel at (x, y) in the next preview frame, or `None` when nothing is attached.
pub fn preview_probe(x: u32, y: u32) -> Option<Vec<u8>> {
    preview_state::with(|s| {
        s.player
            .as_ref()
            .and_then(|p| p.probe(x, y, Duration::from_secs(3)).ok())
    })
    .map(|px| px.to_vec())
}

/// What the preview holds right now, as JSON (test reports and bug diagnostics): the document
/// handed over from Dart and the one the player last received.
#[flutter_rust_bridge::frb(sync)]
pub fn preview_debug() -> String {
    preview_state::with(|s| {
        let doc = s.document.as_ref().map(|d| {
            serde_json::json!({
                "title": d.header.title,
                "revision": d.header.revision,
                "elements": d.root.elements.len(),
                "size": [d.root.width, d.root.height],
                "durationMs": d.root.duration,
            })
        });
        let player = s.player.as_ref().map(|p| {
            let st = p.stats();
            serde_json::json!({
                "documentElements": st.document_elements,
                "documentRevision": st.document_revision,
                "output": [st.output.0, st.output.1],
                "framesRendered": st.frames_rendered,
                "timeMs": st.time_ms,
                "playing": st.playing,
                "lastError": st.last_error,
                "audioClock": st.audio_clock,
                "audioOpens": st.audio_opens,
                "audioOpenMsMax": st.audio_open_ms_max,
            })
        });
        serde_json::json!({
            "document": doc,
            "player": player,
            "windowAttached": s.window != 0,
            "mediaPaths": s.media_paths.len(),
            "audioSources": s.audio_sources.len(),
            "playing": s.playing,
            "lastError": s.last_error,
        })
        .to_string()
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn stats_without_surface_report_detached() {
        preview_load_demo();
        let s = preview_stats();
        assert!(!s.attached);
        assert_eq!(preview_probe(0, 0), None);
        let d: serde_json::Value = serde_json::from_str(&preview_debug()).unwrap();
        assert_eq!(d["player"], serde_json::Value::Null);
        assert!(d["document"]["elements"].as_u64().unwrap() > 0);
    }
}
