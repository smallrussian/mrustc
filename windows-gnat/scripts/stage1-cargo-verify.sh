#!/usr/bin/env bash
# Assemble a standard stage-1 toolchain layout from the mrustc-built rustc + cargo and the
# std that stage-1 rustc built (scripts/stage1-verify.sh), then build, run and test
# tests/cargo-smoke with it (build script, path dependency, unit tests incl. should_panic).
#   build/stage1/bin/{rustc,cargo}.exe
#   build/stage1/lib/rustlib/x86_64-pc-windows-gnu/lib/*.rlib, rsbegin.o, rsend.o
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$ROOT_W"

S1="$ROOT_W/build/stage1"
LIBDIR="$S1/lib/rustlib/$RUSTC_TARGET/lib"
rm -rf "$S1"; mkdir -p "$S1/bin" "$LIBDIR"
cp "$ROOT_W/build/output-$RUSTC_VERSION/rustc.exe" "$ROOT_W/build/output-$RUSTC_VERSION/cargo.exe" "$S1/bin/"
cp "$ROOT_W"/build/stage1-std/*.rlib "$ROOT_W"/build/stage1-std/rs{begin,end}.o "$LIBDIR/"
rm -f "$LIBDIR/libmrustc_standard_library.rlib" "$LIBDIR/libstage1_proc_macro.rlib"   # minicargo wrapper crates
"$S1/bin/rustc.exe" --print sysroot

export RUSTC="$S1/bin/rustc.exe"
export CARGO_TARGET_DIR="$ROOT_W/build/cargo-smoke-target"
export CARGO_HOME="$ROOT_W/build/cargo-home"     # keep away from any user cargo config
cd "$ROOT_W/tests/cargo-smoke"
"$S1/bin/cargo.exe" build --offline --release
"$S1/bin/cargo.exe" run --offline --release
"$S1/bin/cargo.exe" test --offline -p util --lib   # --lib: no rustdoc yet for doc-tests
