# ADR-0001: Flutter for UI, Rust for the engine

Status: accepted (2026-10-23)

## Context
The owner set Flutter + Rust as the baseline stack (PLAN.md §0). The editor needs a frame-accurate engine (model, render, decode, audio, export) that can be tested without a device.

## Decision
- Flutter owns only UI, gestures and navigation.
- Rust owns the document model, undo, rendering, decoding, audio, export and the performance governor. The document's source of truth lives in Rust; Dart receives immutable snapshots and sends commands.
- `mz-ffi` is the only crate Dart sees.

## Consequences
- Engine logic is unit-tested on the host with `cargo test`.
- UI state can never drift from the engine, because Dart never mutates the document itself.
