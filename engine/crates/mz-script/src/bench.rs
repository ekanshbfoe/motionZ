//! The scripting-engine benchmark behind ADR-0019: a project-like workload of expressions,
//! timed for start-up, compilation, per-frame cost and memory. Engines implement [`Engine`];
//! QuickJS is [`QuickJs`], V8 lives in the benchmark-only `mz-script-v8` crate.

use std::time::Instant;

use serde::Serialize;

use crate::{Input, Limits, ScriptHost};

/// Expressions as people write them, cycled to fill the workload.
pub const EXPRESSIONS: [(&str, usize); 10] = [
    ("value * 2", 1),
    ("wiggle(2, 30)", 2),
    ("loop()", 1),
    ("linear(time, 0, 2, 0, 360)", 1),
    ("[value[0] + Math.sin(time * 3) * 40, value[1]]", 2),
    ("clamp(value + time * 90, 0, 720)", 1),
    ("shake(20, 12, 0.5)", 2),
    ("ease(time / 3) * 100", 1),
    (
        "var s = 0; for (var i = 0; i < 20; i++) s += Math.sin(time + i); return value + s;",
        1,
    ),
    ("lerp(value, [0, 0], easeOut(time / 4))", 2),
];

/// Expressions evaluated per frame (a busy project) and frames timed.
pub const PER_FRAME: usize = 200;
pub const FRAMES: usize = 150;

#[derive(Clone, Debug, Default, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct BenchResult {
    pub engine: String,
    /// New runtime with the prelude loaded, ms.
    pub startup_ms: f64,
    /// Compiling every expression once, ms.
    pub compile_ms: f64,
    pub frame_us_mean: f64,
    pub frame_us_p95: f64,
    /// Heap after the run, KiB.
    pub memory_kib: u64,
    /// A checksum of every result, to compare engines.
    pub checksum: f64,
}

/// One engine under test.
pub trait Engine {
    fn name(&self) -> &str;
    /// Compiles (or looks up) and runs one expression.
    fn eval(&mut self, source: &str, input: &Input<'_>) -> Vec<f64>;
    fn memory_bytes(&self) -> u64;
}

pub struct QuickJs(pub ScriptHost);

impl Engine for QuickJs {
    fn name(&self) -> &str {
        "quickjs"
    }
    fn eval(&mut self, source: &str, input: &Input<'_>) -> Vec<f64> {
        self.0.eval(source, input).unwrap_or_default()
    }
    fn memory_bytes(&self) -> u64 {
        self.0.memory_used() as u64
    }
}

/// Starts QuickJS and runs the workload.
pub fn quickjs() -> BenchResult {
    let started = Instant::now();
    let host = ScriptHost::new(Limits::default()).expect("QuickJS starts");
    let startup = started.elapsed();
    let mut r = run(&mut QuickJs(host));
    r.startup_ms = startup.as_secs_f64() * 1000.0;
    r
}

/// Runs the workload on `engine` (start-up is the caller's to time).
pub fn run(engine: &mut dyn Engine) -> BenchResult {
    let keys = [0.0, 1.0];
    let at1 = |t: f64| vec![t.clamp(0.0, 1.0) * 10.0];
    let at2 = |t: f64| vec![t.clamp(0.0, 1.0) * 10.0, 5.0];
    let call = |e: &mut dyn Engine, i: usize, time: f64| {
        let (src, n) = EXPRESSIONS[i % EXPRESSIONS.len()];
        let v1 = [3.0 + i as f64];
        let v2 = [3.0 + i as f64, 7.0];
        let at: &dyn Fn(f64) -> Vec<f64> = if n == 1 { &at1 } else { &at2 };
        e.eval(
            src,
            &Input {
                time,
                value: if n == 1 { &v1 } else { &v2 },
                index: i,
                fps: 30.0,
                duration: 5.0,
                seed: i as u32,
                keys: &keys,
                value_at: at,
            },
        )
    };
    let started = Instant::now();
    for i in 0..EXPRESSIONS.len() {
        call(engine, i, 0.0);
    }
    let compile_ms = started.elapsed().as_secs_f64() * 1000.0;
    let mut frames = Vec::with_capacity(FRAMES);
    let mut checksum = 0.0;
    for f in 0..FRAMES {
        let time = f as f64 / 30.0;
        let t0 = Instant::now();
        for i in 0..PER_FRAME {
            checksum += call(engine, i, time).iter().sum::<f64>();
        }
        frames.push(t0.elapsed().as_secs_f64() * 1e6);
    }
    let mean = frames.iter().sum::<f64>() / frames.len() as f64;
    frames.sort_by(f64::total_cmp);
    BenchResult {
        engine: engine.name().to_owned(),
        startup_ms: 0.0,
        compile_ms,
        frame_us_mean: mean,
        frame_us_p95: frames[(frames.len() * 95 / 100).min(frames.len() - 1)],
        memory_kib: engine.memory_bytes() / 1024,
        checksum: (checksum * 1000.0).round() / 1000.0,
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn quickjs_runs_the_workload() {
        let r = super::quickjs();
        assert!(
            r.frame_us_mean > 0.0 && r.checksum.is_finite() && r.checksum != 0.0,
            "{r:?}"
        );
    }
}
