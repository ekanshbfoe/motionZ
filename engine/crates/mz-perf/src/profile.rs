use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct CpuInfo {
    pub cores: u32,
    /// Cores in the fastest cluster ("big" cores).
    pub big_cores: u32,
    /// Highest core clock, MHz.
    pub max_mhz: u32,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct GpuInfo {
    pub renderer: String,
    pub max_texture_size: u32,
    pub half_float_targets: bool,
    pub max_samples: u32,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CodecCaps {
    pub mime: String,
    pub encoder: bool,
    pub hardware: bool,
    pub max_width: u32,
    pub max_height: u32,
    /// Concurrent instances the codec claims to support.
    pub max_instances: u32,
}

/// Results of the short first-use benchmark (all optional: missing means "not measured").
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct Benchmark {
    /// Megapixels per second of full-screen blending passes.
    pub gpu_fill_mpix_s: Option<f32>,
    /// Decoded frames per second at 1080p with one decoder.
    pub decode_1080_fps: Option<f32>,
    /// 1080p decoders that kept real time simultaneously.
    pub parallel_1080_decoders: Option<u32>,
}

/// Everything known about the device. Built once per app build fingerprint and cached.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct DeviceProfile {
    pub sdk: u32,
    pub total_ram_mb: u32,
    pub low_ram: bool,
    /// Per-app heap class from ActivityManager (MB).
    pub memory_class_mb: u32,
    pub cpu: CpuInfo,
    pub gpu: GpuInfo,
    pub codecs: Vec<CodecCaps>,
    /// `Build.VERSION.MEDIA_PERFORMANCE_CLASS` (0 when not declared).
    pub media_performance_class: u32,
    pub display_hz: f32,
    pub benchmark: Benchmark,
}

/// Capability per resource, each 0.0 (weakest supported device) to 1.0 (flagship).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Scores {
    pub gpu: f32,
    pub decode: f32,
    pub cpu: f32,
    pub memory: f32,
}

fn ramp(v: f32, lo: f32, hi: f32) -> f32 {
    ((v - lo) / (hi - lo)).clamp(0.0, 1.0)
}

impl DeviceProfile {
    /// Hardware decoders for `mime` (largest first).
    pub fn hw_decoders<'a>(&'a self, mime: &'a str) -> impl Iterator<Item = &'a CodecCaps> + 'a {
        self.codecs
            .iter()
            .filter(move |c| !c.encoder && c.hardware && c.mime == mime)
    }

    pub fn scores(&self) -> Scores {
        // Memory: 2 GB → 0, 12 GB → 1; low-RAM devices are capped.
        let mut memory = ramp(self.total_ram_mb as f32, 2048.0, 12288.0);
        if self.low_ram {
            memory = memory.min(0.15);
        }
        // CPU: big cores × clock.
        let cpu = ramp(
            self.cpu.big_cores.max(1) as f32 * self.cpu.max_mhz as f32,
            2.0 * 1500.0,
            4.0 * 3000.0,
        );
        // GPU: benchmark fill rate when measured, else texture limits and features.
        let gpu = match self.benchmark.gpu_fill_mpix_s {
            Some(f) => ramp(f, 300.0, 6000.0),
            None => {
                let mut g = ramp(self.gpu.max_texture_size as f32, 4096.0, 16384.0) * 0.6;
                if self.gpu.half_float_targets {
                    g += 0.2;
                }
                if self.gpu.max_samples >= 4 {
                    g += 0.2;
                }
                g.min(1.0)
            }
        };
        // Decode: benchmark when available, else hardware support, instances and performance class.
        let decode = match (
            self.benchmark.decode_1080_fps,
            self.benchmark.parallel_1080_decoders,
        ) {
            (Some(fps), par) => {
                ramp(fps, 30.0, 240.0) * 0.6 + ramp(par.unwrap_or(1) as f32, 1.0, 6.0) * 0.4
            }
            _ => {
                let best = self
                    .hw_decoders("video/avc")
                    .max_by_key(|c| c.max_width * c.max_height);
                let base = best.map_or(0.0, |c| {
                    ramp(
                        (c.max_width * c.max_height) as f32,
                        1920.0 * 1080.0,
                        3840.0 * 2160.0,
                    ) * 0.5
                        + ramp(c.max_instances as f32, 2.0, 16.0) * 0.3
                });
                (base + ramp(self.media_performance_class as f32, 0.0, 34.0) * 0.2).min(1.0)
            }
        };
        Scores {
            gpu,
            decode,
            cpu,
            memory,
        }
    }
}

#[cfg(test)]
pub(crate) use tests::{high_end, low_end};

#[cfg(test)]
mod tests {
    use super::*;

    pub(crate) fn low_end() -> DeviceProfile {
        DeviceProfile {
            sdk: 29,
            total_ram_mb: 2048,
            low_ram: true,
            memory_class_mb: 128,
            cpu: CpuInfo {
                cores: 8,
                big_cores: 2,
                max_mhz: 1600,
            },
            gpu: GpuInfo {
                renderer: "Mali-G71".into(),
                max_texture_size: 4096,
                half_float_targets: false,
                max_samples: 4,
            },
            codecs: vec![CodecCaps {
                mime: "video/avc".into(),
                encoder: false,
                hardware: true,
                max_width: 1920,
                max_height: 1088,
                max_instances: 4,
            }],
            media_performance_class: 0,
            display_hz: 60.0,
            benchmark: Benchmark::default(),
        }
    }

    pub(crate) fn high_end() -> DeviceProfile {
        DeviceProfile {
            sdk: 36,
            total_ram_mb: 12288,
            low_ram: false,
            memory_class_mb: 512,
            cpu: CpuInfo {
                cores: 8,
                big_cores: 4,
                max_mhz: 3300,
            },
            gpu: GpuInfo {
                renderer: "Adreno (TM) 750".into(),
                max_texture_size: 16384,
                half_float_targets: true,
                max_samples: 4,
            },
            codecs: vec![CodecCaps {
                mime: "video/avc".into(),
                encoder: false,
                hardware: true,
                max_width: 3840,
                max_height: 2160,
                max_instances: 16,
            }],
            media_performance_class: 34,
            display_hz: 120.0,
            benchmark: Benchmark {
                gpu_fill_mpix_s: Some(9000.0),
                decode_1080_fps: Some(400.0),
                parallel_1080_decoders: Some(8),
            },
        }
    }

    #[test]
    fn scores_order_devices() {
        let lo = low_end().scores();
        let hi = high_end().scores();
        assert!(lo.memory < 0.2 && hi.memory == 1.0);
        assert!(
            lo.cpu < hi.cpu && lo.gpu < hi.gpu && lo.decode < hi.decode,
            "{lo:?} {hi:?}"
        );
        for s in [lo, hi] {
            for v in [s.gpu, s.decode, s.cpu, s.memory] {
                assert!((0.0..=1.0).contains(&v));
            }
        }
    }

    #[test]
    fn profile_round_trips_as_json() {
        let p = high_end();
        let back: DeviceProfile =
            serde_json::from_str(&serde_json::to_string(&p).unwrap()).unwrap();
        assert_eq!(back, p);
    }
}
