#!/bin/bash
# Build the Rust 1.90.0 standard library (std, panic_unwind, test) + mrustc's
# libproc_macro for x86_64-pc-windows-gnu with mrustc, using GNAT Pro gcc.
# Equivalent of `make -f minicargo.mk LIBS` in mrustc.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$ROOT_W"

mkdir -p "$OUTDIR"
STDWS="$RUSTCSRC/mrustc-stdlib"
mkdir -p "$STDWS"
# (feature gate needed when real rustc builds this wrapper - see stage1-verify.sh)
printf '#![feature(no_core)]\n#![no_core]\n' > "$STDWS/lib.rs"
cat > "$STDWS/Cargo.toml" <<EOF
[package]
name = "mrustc_standard_library"
version = "0.0.0"
[lib]
path = "lib.rs"
[dependencies]
std = { path = "../library/std" }
panic_unwind = { path = "../library/panic_unwind" }
test = { path = "../library/test" }
rustc-std-workspace-core = { path = "../library/rustc-std-workspace-core" }
rustc-std-workspace-alloc = { path = "../library/rustc-std-workspace-alloc" }
rustc-std-workspace-std = { path = "../library/rustc-std-workspace-std" }
EOF

export STD_ENV_ARCH=x86_64
"$MINICARGO" --vendor-dir "$VENDOR_DIR" --script-overrides "$OVERRIDE_DIR" \
    --output-dir "$OUTDIR" "${MINICARGO_FLAGS[@]}" "$STDWS/"
"$MINICARGO" --output-dir "$OUTDIR" "${MINICARGO_FLAGS[@]}" "$MRUSTC_SRC/lib/libproc_macro"
echo "OK: std built in $OUTDIR"
