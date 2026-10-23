# ADR-0012: Host-first testing, Firebase Test Lab for devices

Status: accepted (2026-10-23)

## Decision
- **Every commit:** the build box has no KVM, so `cargo test`, Mesa-headless golden frames and `flutter test` run here and gate each commit.
- **Devices:** Firebase Test Lab (Spark plan, about 12 runs a day) for device behaviour. Runs over the daily budget are queued in `tools/ftl/queue.jsonl` for the next day.
- **Phase gates** have a blocking host part and a queued device part.
- **Release:** all device gates must pass before release.
