//! GPU fill-rate micro-benchmark for the device profile (PLAN.md §2.2).

use std::time::{Duration, Instant};

use mz_gpu::{BlendState, Format, Gpu, GpuError};

/// Draws full-screen translucent quads into a 1920×1080 target until `budget` elapses (at least
/// one batch) and returns megapixels per second of blended fill.
pub fn gpu_fill_mpix_s(gpu: &mut Gpu, budget: Duration) -> Result<f32, GpuError> {
    let (w, h) = (1920u32, 1080u32);
    let target = gpu.create_target(w, h, Format::Rgba8)?;
    gpu.bind_target(Some(&target), (w, h));
    let quad = [w as f32, 0.0, 0.0, h as f32, 0.0, 0.0];
    // Warm up: compile, allocate, first submission.
    gpu.fill_quad(quad, [0.1, 0.1, 0.1, 0.1], BlendState::Over);
    gpu.finish();
    let started = Instant::now();
    let mut quads = 0u64;
    const BATCH: u64 = 20;
    loop {
        for i in 0..BATCH {
            let a = 0.05 + (i % 5) as f32 * 0.01;
            gpu.fill_quad(quad, [a, a * 0.5, a * 0.25, a], BlendState::Over);
        }
        gpu.finish();
        quads += BATCH;
        if started.elapsed() >= budget {
            break;
        }
    }
    let secs = started.elapsed().as_secs_f64();
    gpu.delete_target(target);
    gpu.check_error("benchmark")?;
    Ok((quads as f64 * (w * h) as f64 / 1e6 / secs) as f32)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mz_gpu::egl::{EglContext, Target};

    #[test]
    fn measures_a_positive_fill_rate() {
        let ctx = EglContext::new(Target::Headless).unwrap();
        let mut gpu = unsafe { Gpu::new(|n| ctx.get_proc_address(n)) }.unwrap();
        let r = gpu_fill_mpix_s(&mut gpu, Duration::from_millis(100)).unwrap();
        eprintln!("llvmpipe fill: {r:.0} Mpix/s");
        assert!(r > 1.0);
    }
}
