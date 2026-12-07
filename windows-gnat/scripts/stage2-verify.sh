#!/usr/bin/env bash
# Verify the x.py stage-2 toolchain (scripts/build-x.sh): rustc built by rustc built by the
# mrustc-built rustc. Runs tests/smoke.rs, then builds/runs/tests tests/cargo-smoke with the
# stage-2 rustc + rustdoc (doc-tests included), driven by the x.py-built cargo.
set -euo pipefail
source "$(dirname "$0")/env.sh"     # GNAT bin on PATH (gcc linker, libgcc_s_seh-1.dll)
cd "$ROOT_W"

S2="$ROOT_W/build/x/$RUSTC_TARGET/stage2"
"$S2/bin/rustc.exe" -vV
"$S2/bin/rustdoc.exe" --version

T="$ROOT_W/build/stage2-test"; mkdir -p "$T"
"$S2/bin/rustc.exe" --edition 2021 -O -C panic=unwind -o "$T/smoke.exe" tests/smoke.rs
"$T/smoke.exe"

export RUSTC="$S2/bin/rustc.exe" RUSTDOC="$S2/bin/rustdoc.exe"
export CARGO_TARGET_DIR="$ROOT_W/build/cargo-smoke-target-s2"
export CARGO_HOME="$ROOT_W/build/cargo-home"
CARGO="$ROOT_W/build/x/$RUSTC_TARGET/stage1-tools-bin/cargo.exe"   # x.py-built (scripts/build-x.sh build --stage 2 src/tools/cargo)
"$CARGO" --version --verbose
cd "$ROOT_W/tests/cargo-smoke"
"$CARGO" build --offline --release
"$CARGO" run --offline --release
"$CARGO" test --offline -p util          # unit tests + doc-tests (rustdoc)
