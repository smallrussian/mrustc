#!/usr/bin/env bash
# Build cargo (from rustc-1.90.0-src/src/tools/cargo) with mrustc/minicargo against the
# mrustc-built std. Mirrors mrustc's minicargo.mk `$(OUTDIR)cargo` rule.
# On windows-gnu cargo needs no OpenSSL (curl uses schannel, git2 uses winhttp); the C
# dependencies (libcurl, libgit2, libssh2, zlib, sqlite) build from their bundled sources
# through the `cc` crate with GNAT gcc ($CC from env.sh).
set -euo pipefail
PARLEVEL="${PARLEVEL:-6}"
source "$(dirname "$0")/env.sh"
cd "$ROOT_W"

export RUSTC_BOOTSTRAP=1
mkdir -p "$OUTDIR/cargo-build"
"$MINICARGO" "$RUSTCSRC/src/tools/cargo" --vendor-dir "$VENDOR_DIR" \
  --output-dir "$OUTDIR/cargo-build" -L "$OUTDIR" "${MINICARGO_FLAGS[@]}"
cp "$OUTDIR/cargo-build/cargo.exe" "$OUTDIR/cargo.exe"
echo "built $OUTDIR/cargo.exe"
