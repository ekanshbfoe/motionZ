//! What the performance system decided, for the debug overlay and device test reports.

use crate::perf_state;

pub struct PerfSnapshot {
    /// Measured GPU fill rate (Mpix/s); 0 until the benchmark has run.
    pub gpu_fill_mpix_s: f32,
    pub has_profile: bool,
    pub sdk: u32,
    pub ram_mb: u32,
    pub low_ram: bool,
    pub big_cores: u32,
    pub max_mhz: u32,
    pub gpu_renderer: String,
    pub hw_video_decoders: u32,
    pub hw_video_encoders: u32,
    pub score_gpu: f32,
    pub score_decode: f32,
    pub score_cpu: f32,
    pub score_memory: f32,
    pub preview_scale: f32,
    pub min_preview_scale: f32,
    pub fps_cap: f32,
    pub max_live_decoders: u32,
    pub proxy_above_short_side: u32,
    pub texture_pool_mb: u32,
    pub effect_lod: f32,
    pub msaa_samples: u32,
    pub half_float: bool,
    pub thermal: String,
    pub memory_pressure: String,
}

#[flutter_rust_bridge::frb(sync)]
pub fn perf_snapshot() -> PerfSnapshot {
    let p = perf_state::effective_profile();
    let live = perf_state::with(|s| s.live);
    let k = perf_state::current_knobs();
    let scores = p.as_ref().map(|p| p.scores());
    let count = |enc: bool| {
        p.as_ref().map_or(0, |p| {
            p.codecs
                .iter()
                .filter(|c| c.hardware && c.encoder == enc)
                .count() as u32
        })
    };
    PerfSnapshot {
        has_profile: p.is_some(),
        gpu_fill_mpix_s: p
            .as_ref()
            .and_then(|p| p.benchmark.gpu_fill_mpix_s)
            .unwrap_or(0.0),
        sdk: p.as_ref().map_or(0, |p| p.sdk),
        ram_mb: p.as_ref().map_or(0, |p| p.total_ram_mb),
        low_ram: p.as_ref().is_some_and(|p| p.low_ram),
        big_cores: p.as_ref().map_or(0, |p| p.cpu.big_cores),
        max_mhz: p.as_ref().map_or(0, |p| p.cpu.max_mhz),
        gpu_renderer: p.as_ref().map_or(String::new(), |p| p.gpu.renderer.clone()),
        hw_video_decoders: count(false),
        hw_video_encoders: count(true),
        score_gpu: scores.map_or(0.0, |s| s.gpu),
        score_decode: scores.map_or(0.0, |s| s.decode),
        score_cpu: scores.map_or(0.0, |s| s.cpu),
        score_memory: scores.map_or(0.0, |s| s.memory),
        preview_scale: k.preview_scale,
        min_preview_scale: k.min_preview_scale,
        fps_cap: k.preview_fps_cap,
        max_live_decoders: k.max_live_decoders,
        proxy_above_short_side: k.proxy_above_short_side,
        texture_pool_mb: (k.texture_pool_bytes >> 20) as u32,
        effect_lod: k.effect_lod,
        msaa_samples: k.msaa_samples,
        half_float: k.half_float,
        thermal: format!("{:?}", live.thermal),
        memory_pressure: format!("{:?}", live.memory),
    }
}

/// Runs the first-use GPU benchmark (about one second) and feeds the result to the quality policy.
/// Returns megapixels per second of blended fill.
pub fn perf_run_gpu_benchmark() -> anyhow::Result<f32> {
    use mz_gpu::egl::{EglContext, Target};
    let ctx = EglContext::new(Target::Headless).map_err(|e| anyhow::anyhow!("{e}"))?;
    let mut gpu = unsafe { mz_gpu::Gpu::new(|n| ctx.get_proc_address(n)) }
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    let mpix = mz_render::bench::gpu_fill_mpix_s(&mut gpu, std::time::Duration::from_millis(800))
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    perf_state::set_benchmark_gpu(mpix);
    Ok(mpix)
}

/// The preview preference from Settings: `auto`, `smooth`, `balanced` or `sharp`.
#[flutter_rust_bridge::frb(sync)]
pub fn perf_set_preview_preference(preference: String) -> anyhow::Result<()> {
    let p = mz_perf::PreviewPreference::from_name(&preference)
        .ok_or_else(|| anyhow::anyhow!("unknown preference {preference}"))?;
    crate::perf_state::with(|s| s.preference = p);
    crate::perf_state::push_to_player();
    Ok(())
}

#[flutter_rust_bridge::frb(sync)]
pub fn perf_preview_preference() -> String {
    crate::perf_state::with(|s| s.preference.name().to_owned())
}
