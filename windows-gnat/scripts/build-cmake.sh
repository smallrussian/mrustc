#!/usr/bin/env bash
# Build CMake 4.2.0 from source with GNAT Pro gcc/g++, configured by an older CMake.
# LLVM 20 needs CMake >= 3.20; CMake 4.2.0 itself only needs CMake >= 3.13 to build, so the
# CMake 3.15 available on the target network can build it. Every compile/link is GNAT's.
#   source: sources/cmake-4.2.0 (see SOURCES.md)   build: build/cmake
#   install: $CMAKE_PREFIX (default build/cmake-install, see env.sh)
# Usage: CMAKE_BOOT=/path/to/cmake-3.15/bin/cmake.exe scripts/build-cmake.sh
set -euo pipefail
source "$(dirname "$0")/env.sh"

CMAKE_BOOT="${CMAKE_BOOT:-cmake}"
JOBS="${JOBS:-$(nproc)}"
SRC="$ROOT_W/sources/cmake-4.2.0"
BLD="$ROOT_W/build/cmake"
INST="$CMAKE_PREFIX"
MAKE_EXE="$(cygpath -m "$(command -v make)")"
"$CMAKE_BOOT" --version | head -1
mkdir -p "$BLD"

if [[ ! -f "$BLD/CMakeCache.txt" ]]; then
  # -S/-B (CMake >= 3.13), not `cd $BLD`: the working directory would resolve a junction
  # back to a path with spaces, which windres's include paths do not survive.
  "$CMAKE_BOOT" -S "$SRC" -B "$BLD" -G "MinGW Makefiles" \
    -DCMAKE_MAKE_PROGRAM="$MAKE_EXE" \
    -DCMAKE_C_COMPILER="$GNAT_W/bin/gcc.exe" \
    -DCMAKE_CXX_COMPILER="$GNAT_W/bin/g++.exe" \
    -DCMAKE_AR="$GNAT_W/bin/ar.exe" \
    -DCMAKE_RANLIB="$GNAT_W/bin/ranlib.exe" \
    -DCMAKE_RC_COMPILER="$GNAT_W/bin/windres.exe" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$INST" \
    -DBUILD_TESTING=OFF \
    -DBUILD_CursesDialog=OFF -DBUILD_QtDialog=OFF \
    -DCMake_ENABLE_DEBUGGER=OFF
fi

# `--build` and `--target install` work in every CMake 3.x (`cmake --install` is 3.15+).
"$CMAKE_BOOT" --build "$BLD" -- -j "$JOBS"
"$CMAKE_BOOT" --build "$BLD" --target install
"$INST/bin/cmake.exe" --version | head -1
