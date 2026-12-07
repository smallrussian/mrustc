#!/usr/bin/env bash
# Stage 2 via rustc's own build system: x.py, with the mrustc-built rustc 1.90.0 + cargo
# (build/stage1, from scripts/stage1-cargo-verify.sh) as the stage-0 toolchain.
#   x.py stage 1 = rustc built by the mrustc-built rustc
#   x.py stage 2 = rustc built by x.py stage 1 (+ rustdoc)
# Config: config/bootstrap.toml.in -> build/bootstrap.toml (GNAT gcc/g++/ar as C/C++ compiler
# and linker, LLVM 20.1.8 from scripts/build-llvm.sh). Python only runs x.py (it builds and runs the Rust bootstrap tool).
# Usage: scripts/build-x.sh [x.py args...]
#   default: build --stage 2 compiler/rustc library src/tools/rustdoc src/tools/cargo
# Build all stage-2 targets in one run: a later x.py run re-creates the stage-2 sysroot and
# drops tools it was not asked for (e.g. rustdoc.exe).
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$RUSTCSRC"

export CARGO_HOME="$ROOT_W/build/cargo-home"   # keep away from any user cargo config
unset RUSTC RUSTFLAGS CARGO_TARGET_DIR RUSTC_BOOTSTRAP
# GNAT's libgcc is built for the win32 thread model: its gthr-win32.o (pulled in by the static
# libstdc++ inside rustc_driver.dll) needs __mingwthr_key_dtor from libmingw32, but rustc's
# windows-gnu link line puts -lmingw32 before -lgcc. User link args go after the target's
# late link args, so repeat the pair there.
GNAT_LINK_FIX="-Clink-arg=-lmingw32 -Clink-arg=-lgcc"
export RUSTFLAGS_BOOTSTRAP="$GNAT_LINK_FIX" RUSTFLAGS_NOT_BOOTSTRAP="$GNAT_LINK_FIX"
JOBS="${JOBS:-8}"
if [[ $# -eq 0 ]]; then
    set -- build --stage 2 compiler/rustc library src/tools/rustdoc src/tools/cargo
fi
# Python: any Python 3 (32- or 64-bit) runs x.py; PYTHON=... to pick one.
PYTHON="${PYTHON:-python}"
CONFIG="$ROOT_W/build/bootstrap.toml"
mkdir -p "$ROOT_W/build"
sed -e "s#@ROOT_W@#$ROOT_W#g" -e "s#@GNAT_W@#$GNAT_W#g" -e "s#@LLVM_CONFIG@#$LLVM_CONFIG#g" \
    "$ROOT_W/config/bootstrap.toml.in" > "$CONFIG"
"$PYTHON" x.py "$@" --config "$CONFIG" -j "$JOBS"
