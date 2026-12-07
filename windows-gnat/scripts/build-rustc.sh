#!/usr/bin/env bash
# Build rustc 1.90.0 (compiler/rustc + rustc_driver) with mrustc/minicargo,
# against the std from build-std.sh and the LLVM from build-llvm.sh.
# Mirrors mrustc's minicargo.mk `$(OUTDIR)rustc` rule, with Windows paths.
set -euo pipefail
PARLEVEL="${PARLEVEL:-4}"
source "$(dirname "$0")/env.sh"
cd "$ROOT_W"

[[ -x "$LLVM_CONFIG" ]] || echo "warning: $LLVM_CONFIG missing yet (run build-llvm.sh); rustc_llvm will fail"

export CFG_COMPILER_HOST_TRIPLE="$RUSTC_TARGET"
export LLVM_CONFIG
export CFG_RELEASE="$RUSTC_VERSION"
export CFG_RELEASE_CHANNEL=stable
export CFG_VERSION="$RUSTC_VERSION-stable-mrustc"
export CFG_PREFIX=mrustc
export CFG_LIBDIR_RELATIVE=lib
export RUSTC_INSTALL_BINDIR=bin
export RUSTC_BOOTSTRAP=1
# rustc_llvm's build script *removes* $REAL_LIBRARY_PATH_VAR when REAL_LIBRARY_PATH
# is unset. Upstream uses LD_LIBRARY_PATH; on Windows the loader path is PATH, which
# must survive (llvm-config.exe needs GNAT's libstdc++ DLL), so point it at a dummy.
export REAL_LIBRARY_PATH_VAR=MRUSTC_UNUSED_LIBRARY_PATH

mkdir -p "$OUTDIR/rustc-build"
"$MINICARGO" "$RUSTCSRC/compiler/rustc" --vendor-dir "$VENDOR_DIR" \
  --output-dir "$OUTDIR/rustc-build" -L "$OUTDIR" "${MINICARGO_FLAGS[@]}" \
  --features llvm
cp "$OUTDIR/rustc-build/rustc_main.exe" "$OUTDIR/rustc.exe"
echo "built $OUTDIR/rustc.exe"
