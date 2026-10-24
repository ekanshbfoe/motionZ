use serde::{Deserialize, Serialize};

use crate::profile::{DeviceProfile, Scores};

/// Android thermal status, simplified.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
pub enum Thermal {
    #[default]
    None,
    Light,
    Moderate,
    Severe,
    Critical,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
pub enum MemoryPressure {
    #[default]
    Normal,
    /// `onTrimMemory(RUNNING_LOW)` or similar.
    Low,
    /// `onTrimMemory(RUNNING_CRITICAL)`.
    Critical,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct LiveState {
    pub thermal: Thermal,
    pub memory: MemoryPressure,
}

/// Everything the rest of the engine tunes. Preview knobs come from the device; export knobs are fixed.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Knobs {
    /// Starting preview resolution as a fraction of the preview view (the governor moves it).
    pub preview_scale: f32,
    /// Lowest scale the governor may reach.
    pub min_preview_scale: f32,
    pub preview_fps_cap: f32,
    pub max_live_decoders: u32,
    /// Sources whose short side exceeds this (px) get a proxy for preview. `u32::MAX` = never.
    pub proxy_above_short_side: u32,
    pub texture_pool_bytes: u64,
    pub undo_bytes: u64,
    /// 0..1: reduction of expensive effect work (blur taps, iterations). Preview only.
    pub effect_lod: f32,
    pub msaa_samples: u32,
    pub worker_threads: u32,
    /// Timeline thumbnail height in px.
    pub thumbnail_px: u32,
    pub half_float: bool,
}

impl Knobs {
    /// Used until a device profile is known: full scale, but free to drop as low as needed.
    pub fn untuned() -> Knobs {
        Knobs {
            preview_scale: 1.0,
            min_preview_scale: 0.33,
            preview_fps_cap: 60.0,
            max_live_decoders: 2,
            proxy_above_short_side: 1080,
            texture_pool_bytes: 128 * MB,
            undo_bytes: 32 * MB,
            effect_lod: 1.0,
            msaa_samples: 0,
            worker_threads: 2,
            thumbnail_px: 128,
            half_float: false,
        }
    }
}

pub struct QualityPolicy;

const MB: u64 = 1 << 20;

fn lerp(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t.clamp(0.0, 1.0)
}

/// The user's preview choice in Settings: the device decides, or a fixed lean.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum PreviewPreference {
    #[default]
    Auto,
    /// Lighter preview for smooth playback.
    Smooth,
    Balanced,
    /// Full resolution and detail, even if playback stutters.
    Sharp,
}

impl PreviewPreference {
    pub fn name(self) -> &'static str {
        match self {
            PreviewPreference::Auto => "auto",
            PreviewPreference::Smooth => "smooth",
            PreviewPreference::Balanced => "balanced",
            PreviewPreference::Sharp => "sharp",
        }
    }

    pub fn from_name(s: &str) -> Option<Self> {
        [Self::Auto, Self::Smooth, Self::Balanced, Self::Sharp]
            .into_iter()
            .find(|p| p.name() == s)
    }
}

impl QualityPolicy {
    /// Preview knobs for this device right now.
    pub fn preview(profile: &DeviceProfile, live: LiveState) -> Knobs {
        Self::preview_with(profile, live, PreviewPreference::Auto)
    }

    /// Preview knobs with the user's preference applied to the device's score. Heat and memory
    /// limits still apply on top.
    pub fn preview_with(
        profile: &DeviceProfile,
        live: LiveState,
        pref: PreviewPreference,
    ) -> Knobs {
        let s: Scores = profile.scores();
        let device = s.gpu * 0.45 + s.decode * 0.25 + s.cpu * 0.2 + s.memory * 0.1;
        let overall = match pref {
            PreviewPreference::Auto => device,
            PreviewPreference::Smooth => device.min(0.2),
            PreviewPreference::Balanced => 0.45,
            PreviewPreference::Sharp => device.max(0.8),
        };
        let mut k = Knobs {
            preview_scale: lerp(0.5, 1.0, overall * 1.4),
            min_preview_scale: if overall < 0.3 { 0.33 } else { 0.5 },
            preview_fps_cap: if overall < 0.25 {
                30.0
            } else {
                profile.display_hz.clamp(30.0, 60.0)
            },
            max_live_decoders: (lerp(1.0, 8.0, s.decode).round() as u32).max(1),
            proxy_above_short_side: if s.decode < 0.2 {
                720
            } else if s.decode < 0.6 {
                1080
            } else {
                2160
            },
            texture_pool_bytes: (lerp(64.0, 512.0, s.memory) as u64) * MB,
            undo_bytes: (lerp(16.0, 128.0, s.memory) as u64) * MB,
            effect_lod: lerp(0.5, 1.0, s.gpu * 1.5),
            msaa_samples: if s.gpu >= 0.4 && profile.gpu.max_samples >= 4 {
                4
            } else {
                0
            },
            worker_threads: profile.cpu.big_cores.clamp(2, 6),
            thumbnail_px: if s.memory < 0.3 { 96 } else { 192 },
            half_float: profile.gpu.half_float_targets,
        };
        // Respect the app's heap class: never budget more than a quarter of it for textures.
        let heap_cap = (profile.memory_class_mb as u64).max(64) * MB / 4;
        k.texture_pool_bytes = k.texture_pool_bytes.min(heap_cap.max(48 * MB));
        match live.thermal {
            Thermal::Moderate => {
                k.preview_fps_cap = k.preview_fps_cap.min(30.0);
                k.preview_scale = k.preview_scale.min(0.75);
            }
            Thermal::Severe | Thermal::Critical => {
                k.preview_fps_cap = k.preview_fps_cap.min(24.0);
                k.preview_scale = k.preview_scale.min(0.5);
                k.effect_lod = k.effect_lod.min(0.5);
                k.max_live_decoders = k.max_live_decoders.min(2);
            }
            _ => {}
        }
        match live.memory {
            MemoryPressure::Low => {
                k.texture_pool_bytes /= 2;
                k.undo_bytes /= 2;
            }
            MemoryPressure::Critical => {
                k.texture_pool_bytes = (k.texture_pool_bytes / 4).max(32 * MB);
                k.undo_bytes = (k.undo_bytes / 4).max(4 * MB);
                k.max_live_decoders = k.max_live_decoders.min(1);
            }
            MemoryPressure::Normal => {}
        }
        k.preview_scale = k.preview_scale.max(k.min_preview_scale);
        k
    }

    /// Export knobs: identical on every device so output pixels never depend on the phone.
    /// (Execution, such as how many decoders run at once, is scheduled separately.)
    pub fn export() -> Knobs {
        Knobs {
            preview_scale: 1.0,
            min_preview_scale: 1.0,
            preview_fps_cap: f32::INFINITY,
            max_live_decoders: 1,
            proxy_above_short_side: u32::MAX,
            texture_pool_bytes: 256 * MB,
            undo_bytes: 0,
            effect_lod: 1.0,
            msaa_samples: 4,
            worker_threads: 2,
            thumbnail_px: 0,
            half_float: true,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::profile::{high_end, low_end};

    #[test]
    fn low_end_previews_lighter() {
        let lo = QualityPolicy::preview(&low_end(), LiveState::default());
        let hi = QualityPolicy::preview(&high_end(), LiveState::default());
        assert!(lo.preview_scale < hi.preview_scale, "{lo:?}");
        assert_eq!(hi.preview_scale, 1.0);
        assert!(lo.max_live_decoders < hi.max_live_decoders);
        assert!(lo.proxy_above_short_side < hi.proxy_above_short_side);
        assert!(lo.texture_pool_bytes < hi.texture_pool_bytes);
        assert!(lo.effect_lod < 1.0 && hi.effect_lod == 1.0);
        assert_eq!(hi.msaa_samples, 4);
        assert!(!lo.half_float && hi.half_float);
    }

    #[test]
    fn preferences_lean_the_preview() {
        let p = high_end();
        let auto = QualityPolicy::preview(&p, LiveState::default());
        let smooth =
            QualityPolicy::preview_with(&p, LiveState::default(), PreviewPreference::Smooth);
        assert!(smooth.preview_scale < auto.preview_scale);
        let sharp =
            QualityPolicy::preview_with(&low_end(), LiveState::default(), PreviewPreference::Sharp);
        let lo = QualityPolicy::preview(&low_end(), LiveState::default());
        assert!(sharp.preview_scale > lo.preview_scale);
        // Heat still wins over a preference.
        let hot = QualityPolicy::preview_with(
            &p,
            LiveState {
                thermal: Thermal::Severe,
                ..Default::default()
            },
            PreviewPreference::Sharp,
        );
        assert!(hot.preview_fps_cap <= 24.0);
        assert_eq!(
            PreviewPreference::from_name("balanced"),
            Some(PreviewPreference::Balanced)
        );
    }

    #[test]
    fn heat_and_memory_pressure_shed_load() {
        let p = high_end();
        let cool = QualityPolicy::preview(&p, LiveState::default());
        let hot = QualityPolicy::preview(
            &p,
            LiveState {
                thermal: Thermal::Severe,
                ..Default::default()
            },
        );
        assert!(
            hot.preview_scale <= 0.5 && hot.preview_fps_cap <= 24.0 && hot.max_live_decoders <= 2
        );
        let tight = QualityPolicy::preview(
            &p,
            LiveState {
                memory: MemoryPressure::Critical,
                ..Default::default()
            },
        );
        assert!(tight.texture_pool_bytes < cool.texture_pool_bytes && tight.max_live_decoders == 1);
    }

    #[test]
    fn export_knobs_ignore_the_device() {
        let e = QualityPolicy::export();
        assert_eq!(e.preview_scale, 1.0);
        assert_eq!(e.effect_lod, 1.0);
        assert_eq!(e.proxy_above_short_side, u32::MAX);
        assert_eq!(e, QualityPolicy::export());
    }

    #[test]
    fn heap_class_caps_the_texture_pool() {
        let mut p = high_end();
        p.memory_class_mb = 192;
        let k = QualityPolicy::preview(&p, LiveState::default());
        assert!(k.texture_pool_bytes <= 48 * MB.max(192 * MB / 4));
    }
}
