#!/usr/bin/env bash
# Apply mrustc's own compatibility patch (rustc-1.90.0-src.patch, from the mrustc tree) to
# sources/rustc-1.90.0-src with the GNAT-built minipatch, as mrustc's minicargo.mk does.
# The patched tree is marked by a copy of the patch in dl-version, so reruns do nothing.
set -euo pipefail
source "$(dirname "$0")/env.sh"
PATCH="$MRUSTC_SRC/rustc-$RUSTC_VERSION-src.patch"
MARK="$RUSTCSRC/dl-version"
if [[ -f "$MARK" ]] && cmp -s "$PATCH" "$MARK"; then
    echo "OK: $RUSTCSRC already patched"
    exit 0
fi
"$ROOT/build/mrustc/bin/minipatch.exe" "$PATCH" "$RUSTCSRC" < /dev/null
cp "$PATCH" "$MARK"
echo "OK: patched $RUSTCSRC"
