# ADR-0011: Adaptive preview, deterministic export

Status: accepted (2026-10-23)

## Decision
- `mz-perf` builds a `DeviceProfile` (static probes plus a ≤ 3 s lazy benchmark) and continuous capability scores.
- A pure `QualityPolicy` function maps the profile, the scores and live state to knobs: preview scale, fps cap, decoder count, proxies, cache and undo budgets, preview effect LOD, MSAA and threads.
- A runtime governor adjusts preview quality from frame times, thermal state and memory pressure.
- Export always uses the full-quality policy. Only its execution adapts: tiling, decoder budget, thermal pauses and checkpoints.
- **Gate:** exporting with a forced low profile and a forced high profile must produce identical pre-encoder frame hashes.
