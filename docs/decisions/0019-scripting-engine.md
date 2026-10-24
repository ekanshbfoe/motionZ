# ADR-0019: QuickJS for expressions

Status: accepted on host results; to be confirmed by the queued device run (`script-bench`,
a10 and SC-51E)

## Context
P14 adds expressions: JavaScript on any animatable property, evaluated every frame in preview
and export, with time and memory budgets. PLAN.md asks to choose between QuickJS and V8 by a
benchmark of start-up, memory and per-frame cost on low- and high-end phones.

## Benchmark
`mz-script::bench`: 200 expressions per frame (a busy project), cycling ten realistic ones
(arithmetic, `wiggle`, `loop`, `linear`, `shake`, easing, a 20-step loop), 150 frames. Both
engines run the same prelude and the same compiled wrappers, with the same native `__noise` and
`__valueAt`; their results match to the checksum.

| Host (x86-64, release) | Start-up | Compile 10 | Per frame (mean / p95) | Heap |
|---|---|---|---|---|
| QuickJS (rquickjs 0.9) | 0.5 ms | 0.4 ms | 386 / 394 µs | 128 KiB |
| V8 (rusty_v8 0.92) | 2.0 ms | 0.4 ms | 91 / 142 µs | 734 KiB |

Device numbers land in the `script-bench` report; this ADR is updated with them.

## Decision
QuickJS (`rquickjs`, MIT), embedded in the engine:
- Per-frame cost is well inside budget (0.4 ms of a 33 ms frame for 200 expressions on the
  host; the low-end phone is expected around 4–6× slower, still a small share of a frame).
  V8's JIT advantage only matters for workloads far heavier than expressions.
- Start-up and memory favour QuickJS by 4× and ~6×, which matters for many layers' evaluation
  contexts, low-RAM phones and keeping an engine alive in the background exporter.
- Maintainability decides it: rusty_v8 stopped publishing Android libraries after 0.92 (2024),
  so shipping V8 means either a frozen, unpatched V8 or building V8 from source (tens of GB of
  disk and hours per build), against the project's 20 GB build box and $0 budget. QuickJS
  builds from source with the NDK in seconds and is updated with the crate.
- Budgets: a 32 MB runtime limit, a 512 KB stack, and a per-call deadline through QuickJS's
  interrupt handler (20 ms in preview, 250 ms in export); a runtime that runs out of memory is
  replaced. Failing expressions fall back to the property's animated value and are reported.

V8 stays only in the benchmark crate (`mz-script-v8`, `v8-bench` builds); it is never shipped.

## Consequences
- If the device run shows QuickJS above ~8 ms per frame for this workload on the a10, revisit
  (cache results for static inputs first, then reconsider the engine).
