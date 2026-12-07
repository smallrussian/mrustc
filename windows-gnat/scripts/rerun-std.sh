#!/bin/bash
# Re-run the failing libstd mrustc command directly (outside minicargo), so fatal
# messages are not lost. Extra args are appended (e.g. stop-after flags).
source "$(dirname "$0")/env.sh"
cd "$ROOT_W"
grep -m1 "^D:" "$OUTDIR/libstd.rlib_dbg.txt" | tr '\' '/' \
  | sed 's| -o [^ ]*libstd.rlib | -o $OUTDIR/dbgstd.rlib |; s| -C emit-depfile=[^ ]*||' > build/stdcmd.txt
export OUT_DIR=$OUTDIR/build_std STD_ENV_ARCH=x86_64 CARGO_CRATE_NAME=std CARGO_MANIFEST_DIR=$RUSTCSRC/library/std \
  CARGO_PKG_NAME=std CARGO_PKG_VERSION=0.0.0 CARGO_PKG_VERSION_MAJOR=0 CARGO_PKG_VERSION_MINOR=0 CARGO_PKG_VERSION_PATCH=0
bash -c "$(cat build/stdcmd.txt) $*" < /dev/null
