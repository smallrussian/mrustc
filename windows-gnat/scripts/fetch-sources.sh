#!/usr/bin/env bash
# Fetch, verify and unpack the third-party sources (see SOURCES.md):
#   sources/dl/rustc-1.90.0-src.tar.xz  -> sources/rustc-1.90.0-src/
#   sources/dl/cmake-4.2.0.tar.gz       -> sources/cmake-4.2.0/
# Offline machines: copy both tarballs into sources/dl/ first; nothing is downloaded when a
# file is already there. Every tarball is checked against the SHA-256 below either way.
set -euo pipefail
source "$(dirname "$0")/env.sh"
DL="$ROOT/sources/dl"
mkdir -p "$DL"

RUSTC_TAR=rustc-$RUSTC_VERSION-src.tar.xz
RUSTC_URL=https://static.rust-lang.org/dist/$RUSTC_TAR
RUSTC_SHA=6bfeaddd90ffda2f063492b092bfed925c4b8c701579baf4b1316e021470daac
CMAKE_TAR=cmake-4.2.0.tar.gz
CMAKE_URL=https://github.com/Kitware/CMake/releases/download/v4.2.0/$CMAKE_TAR
CMAKE_SHA=4104e94657d247c811cb29985405a360b78130b5d51e7f6daceb2447830bd579

fetch() {  # <file> <url> <sha256>
    local f="$DL/$1"
    if [[ ! -f "$f" ]]; then
        echo "downloading $2"
        curl -fL --retry 3 -o "$f.part" "$2"
        mv "$f.part" "$f"
    fi
    echo "$3 *$f" | sha256sum -c -
}
fetch "$RUSTC_TAR" "$RUSTC_URL" "$RUSTC_SHA"
fetch "$CMAKE_TAR" "$CMAKE_URL" "$CMAKE_SHA"

cd "$ROOT/sources"
if [[ ! -f "rustc-$RUSTC_VERSION-src/x.py" ]]; then
    echo "unpacking $RUSTC_TAR"
    # 4 symlinks under src/llvm-project/clang/test (clang test fixtures, unused) cannot be
    # created on Windows without privileges; tar reports them and exits non-zero.
    tar -xJf "dl/$RUSTC_TAR" || true
    [[ -f "rustc-$RUSTC_VERSION-src/x.py" && -d "rustc-$RUSTC_VERSION-src/vendor" ]] \
        || { echo "error: unpacking $RUSTC_TAR failed" >&2; exit 1; }
fi
if [[ ! -f cmake-4.2.0/CMakeLists.txt ]]; then
    echo "unpacking $CMAKE_TAR"
    tar -xzf "dl/$CMAKE_TAR"
fi
echo "OK: sources in $ROOT_W/sources"
