//! Dynamic performance (PLAN.md §2, ADR-0011).
//!
//! **Preview adapts, export does not.** A [`DeviceProfile`] (static probes plus an optional short
//! benchmark) becomes continuous [`Scores`]. [`QualityPolicy::preview`] turns scores and live
//! state (thermal, memory pressure) into [`Knobs`]; the [`Governor`] then nudges the preview
//! scale frame by frame. [`QualityPolicy::export`] ignores the device entirely, so every phone
//! renders identical export pixels; only scheduling (tiling, decoder count, pauses) adapts.

mod governor;
mod policy;
mod profile;

pub use governor::{Governor, GovernorConfig, GovernorEvent};
pub use policy::{Knobs, LiveState, MemoryPressure, PreviewPreference, QualityPolicy, Thermal};
pub use profile::{Benchmark, CodecCaps, CpuInfo, DeviceProfile, GpuInfo, Scores};
