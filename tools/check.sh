#!/usr/bin/env bash
# Host gate run before every commit: engine tests, licence gate, Dart analysis and tests (ADR-0012).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
source "$root/scripts/build-env.sh"

step() { printf '\n== %s\n' "$*"; }

step "cargo fmt --check"
(cd "$root/engine" && cargo fmt --all -- --check)
step "cargo clippy"
(cd "$root/engine" && cargo clippy --workspace --all-targets -q -- -D warnings)
step "cargo test"
(cd "$root/engine" && cargo test --workspace -q)
step "cargo deny"
(cd "$root/engine" && cargo deny check licenses bans sources 2>&1 | tail -1)
step "flutter analyze"
(cd "$root/app" && flutter analyze --no-pub)
step "flutter test"
(cd "$root/app" && flutter test --no-pub -r compact)
printf '\nhost gate: OK\n'
