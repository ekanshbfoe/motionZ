// The setters are called from the Android JNI layer; on other hosts only tests use them.
#![cfg_attr(not(target_os = "android"), allow(dead_code))]

//! Device profile and live conditions → preview knobs (ADR-0011).

use std::sync::Mutex;

use mz_perf::{
    DeviceProfile, Knobs, LiveState, MemoryPressure, PreviewPreference, QualityPolicy, Thermal,
};

use crate::preview_state;

#[derive(Default)]
pub struct PerfState {
    pub profile: Option<DeviceProfile>,
    pub live: LiveState,
    pub preference: PreviewPreference,
}

static STATE: Mutex<Option<PerfState>> = Mutex::new(None);

pub fn with<R>(f: impl FnOnce(&mut PerfState) -> R) -> R {
    let mut g = STATE.lock().unwrap_or_else(|p| p.into_inner());
    f(g.get_or_insert_with(PerfState::default))
}

/// The profile with GPU facts filled in from the render thread when the probe could not know them.
pub fn effective_profile() -> Option<DeviceProfile> {
    let mut p = with(|s| s.profile.clone())?;
    // Reading the player's GPU facts needs the preview lock; skip when this thread already holds it.
    if p.gpu.max_texture_size == 0 && !preview_state::held_by_current_thread() {
        let st = preview_state::with(|s| s.player.as_ref().map(|pl| pl.stats()));
        if let Some(st) = st.filter(|st| st.gpu_max_texture_size > 0) {
            p.gpu.renderer = st.gpu_renderer;
            p.gpu.max_texture_size = st.gpu_max_texture_size;
            p.gpu.half_float_targets = st.gpu_half_float;
            p.gpu.max_samples = st.gpu_max_samples;
        }
    }
    Some(p)
}

pub fn current_knobs() -> Knobs {
    let (live, pref) = with(|s| (s.live, s.preference));
    match effective_profile() {
        Some(p) => QualityPolicy::preview_with(&p, live, pref),
        None => Knobs::untuned(),
    }
}

/// Recomputes knobs and hands them to the player (never holds both locks at once).
/// Must not be called while holding the preview lock.
pub fn push_to_player() {
    let k = current_knobs();
    preview_state::with(|s| {
        if let Some(p) = &s.player {
            let _ = p.set_policy(k);
        }
    });
}

pub fn set_profile_json(json: &str) -> Result<(), String> {
    let mut p: DeviceProfile = serde_json::from_str(json).map_err(|e| e.to_string())?;
    with(|s| {
        // Keep benchmark results measured before the probe arrived.
        if let Some(old) = &s.profile {
            if p.benchmark.gpu_fill_mpix_s.is_none() {
                p.benchmark.gpu_fill_mpix_s = old.benchmark.gpu_fill_mpix_s;
            }
        }
        s.profile = Some(p);
    });
    push_to_player();
    Ok(())
}

/// Stores a GPU benchmark result (kept even if the profile arrives later).
pub fn set_benchmark_gpu(mpix_s: f32) {
    with(|s| {
        let p = s.profile.get_or_insert_with(DeviceProfile::default);
        p.benchmark.gpu_fill_mpix_s = Some(mpix_s);
    });
    push_to_player();
}

pub fn set_thermal(level: i32) {
    let t = match level {
        i32::MIN..=0 => Thermal::None,
        1 => Thermal::Light,
        2 => Thermal::Moderate,
        3 => Thermal::Severe,
        _ => Thermal::Critical,
    };
    with(|s| s.live.thermal = t);
    push_to_player();
}

pub fn set_memory_pressure(level: i32) {
    let m = match level {
        i32::MIN..=0 => MemoryPressure::Normal,
        1 => MemoryPressure::Low,
        _ => MemoryPressure::Critical,
    };
    with(|s| s.live.memory = m);
    push_to_player();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn profile_json_and_levels() {
        let json = r#"{"sdk":34,"total_ram_mb":8192,"low_ram":false,"memory_class_mb":512,
            "cpu":{"cores":8,"big_cores":3,"max_mhz":3000},
            "gpu":{"renderer":"","max_texture_size":0,"half_float_targets":false,"max_samples":0},
            "codecs":[{"mime":"video/avc","encoder":false,"hardware":true,"max_width":3840,"max_height":2160,"max_instances":16}],
            "media_performance_class":33,"display_hz":120.0,"benchmark":{}}"#;
        set_profile_json(json).unwrap();
        assert!(with(|s| s.profile.as_ref().map(|p| p.sdk)) == Some(34));
        set_thermal(3);
        assert_eq!(with(|s| s.live.thermal), Thermal::Severe);
        assert!(current_knobs().preview_scale <= 0.5);
        set_thermal(0);
        set_memory_pressure(2);
        assert_eq!(with(|s| s.live.memory), MemoryPressure::Critical);
        set_memory_pressure(0);
        assert!(set_profile_json("{not json").is_err());
    }
}
