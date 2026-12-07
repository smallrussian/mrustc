#!/usr/bin/env bash
# Verify the mrustc-built rustc 1.90 ("stage 1"): use it as the compiler to build the
# full standard library (std, panic_unwind, test) from source, then compile and run
# tests/smoke.rs with it. Codegen goes through LLVM 20; linking through GNAT gcc/ld.
set -euo pipefail
PARLEVEL="${PARLEVEL:-8}"
source "$(dirname "$0")/env.sh"
OUTDIR="$ROOT_W/build/stage1-std"
cd "$ROOT_W"

RUSTC="$ROOT_W/build/output-$RUSTC_VERSION/rustc.exe"
export MRUSTC_PATH="$RUSTC"   # minicargo drives real rustc when the compiler is named rustc
export RUSTC_BOOTSTRAP=1
export STD_ENV_ARCH=x86_64
mkdir -p "$OUTDIR"
"$MINICARGO" --vendor-dir "$VENDOR_DIR" --script-overrides "$OVERRIDE_DIR" \
    --output-dir "$OUTDIR" "${MINICARGO_FLAGS[@]}" "$RUSTCSRC/mrustc-stdlib/"
# proc_macro too: x.py's stage-0 sysroot needs it for the compiler's own proc-macro crates.
# (Separate wrapper so the mrustc std build in build-std.sh is unchanged.)
PMWS="$RUSTCSRC/stage1-procmacro"
mkdir -p "$PMWS"
printf '#![feature(no_core)]
#![no_core]
' > "$PMWS/lib.rs"
cat > "$PMWS/Cargo.toml" <<EOF2
[package]
name = "stage1_proc_macro"
version = "0.0.0"
[lib]
path = "lib.rs"
[dependencies]
proc_macro = { path = "../library/proc_macro" }
rustc-std-workspace-core = { path = "../library/rustc-std-workspace-core" }
rustc-std-workspace-std = { path = "../library/rustc-std-workspace-std" }
EOF2
"$MINICARGO" --vendor-dir "$VENDOR_DIR" --script-overrides "$OVERRIDE_DIR"     --output-dir "$OUTDIR" "${MINICARGO_FLAGS[@]}" "$PMWS/"
echo "OK: std + proc_macro built by stage-1 rustc in $OUTDIR"

# windows-gnu startup objects (normally in the sysroot), as rustc's bootstrap builds them.
# rustc looks for them in the -L search path.
for f in rsbegin rsend; do
    "$RUSTC" --target "$RUSTC_TARGET" --emit=obj -o "$OUTDIR/$f.o" "$RUSTCSRC/library/rtstartup/$f.rs"
done

T="$ROOT_W/build/stage1-test"
mkdir -p "$T"
for prog in hello smoke; do
    src="$ROOT_W/tests/$prog.rs"
    [[ -f "$src" ]] || continue
    "$RUSTC" --edition 2021 -O -C panic=unwind --target "$RUSTC_TARGET" \
        -L "$OUTDIR" -o "$T/$prog.exe" "$src"
    "$T/$prog.exe"
done
