#!/usr/bin/env bash
# Run the whole bootstrap in order (see README.md). Each step can also be run on its own;
# most are incremental, so rerunning after a failure continues where it stopped.
#   CMAKE_BOOT=<cmake 3.13+ exe>  configures the CMake 4.2.0 build (default: cmake on PATH)
#   PYTHON=<python exe>           runs LLVM's configure and x.py (default: python on PATH)
set -euo pipefail
S="$(cd "$(dirname "$0")" && pwd)"
step() { echo; echo "=== $* ==="; "$@"; }

step bash "$S/fetch-sources.sh"
step bash "$S/build-mrustc.sh"
step bash "$S/prepare-rustc-src.sh"
step bash "$S/make-gnat-compat.sh"
step bash "$S/build-std.sh"            # std with mrustc
step bash "$S/smoke-test.sh"
step bash "$S/build-cmake.sh"          # CMake 4.2.0 (LLVM 20 needs CMake >= 3.20)
step bash "$S/build-llvm.sh"           # LLVM 20.1.8
step bash "$S/build-rustc.sh"          # rustc 1.90.0 with mrustc
step bash "$S/stage1-verify.sh"        # std rebuilt by that rustc
step bash "$S/build-cargo.sh"          # cargo 1.90.0 with mrustc
step bash "$S/stage1-cargo-verify.sh"  # assembles build/stage1
step bash "$S/build-x.sh"              # x.py stage 1 + stage 2, rustdoc, cargo
step bash "$S/stage2-verify.sh"
echo; echo "=== DONE: build/x/x86_64-pc-windows-gnu/stage2 ==="
