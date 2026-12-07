#!/usr/bin/env bash
# Build LLVM (from rustc's bundled src/llvm-project) with GNAT Pro gcc/g++.
# CMake is used only as a build-file generator; GNU make drives the build.
# LLVM 20 needs CMake >= 3.20: by default this uses the CMake built from source by
# scripts/build-cmake.sh ($CMAKE_PREFIX); override with CMAKE=/path/to/cmake.exe.
# LLVM's configure needs a Python 3 interpreter (32- or 64-bit; PYTHON=... to pick one).
# Every compile/link is done by GNAT Pro's toolchain.
#   out-of-tree build: build/llvm      install: $LLVM_PREFIX (default build/llvm-install, see env.sh)
set -euo pipefail
source "$(dirname "$0")/env.sh"

JOBS="${JOBS:-$(nproc)}"
LLVM_SRC="$RUSTCSRC/src/llvm-project/llvm"
BLD="${LLVM_BUILD_DIR:-$ROOT_W/build/llvm}"
# llvm-config reports its *resolved* location (through the junction, back to the
# path with a space), and rustc_llvm splits its flags on whitespace, so install
# to a real space-free directory.
INST="$LLVM_PREFIX"
MAKE_EXE="$(cygpath -m "$(command -v make)")"
CMAKE="${CMAKE:-$CMAKE_PREFIX/bin/cmake.exe}"
PYTHON="${PYTHON:-$(command -v python)}"
"$CMAKE" --version | head -1
mkdir -p "$BLD"

if [[ ! -f "$BLD/CMakeCache.txt" ]]; then
  "$CMAKE" -S "$LLVM_SRC" -B "$BLD" -G "MinGW Makefiles" \
    -DPython3_EXECUTABLE="$(cygpath -m "$PYTHON")" \
    -DCMAKE_MAKE_PROGRAM="$MAKE_EXE" \
    -DCMAKE_C_COMPILER="$GNAT_W/bin/gcc.exe" \
    -DCMAKE_CXX_COMPILER="$GNAT_W/bin/g++.exe" \
    -DCMAKE_AR="$GNAT_W/bin/ar.exe" \
    -DCMAKE_RANLIB="$GNAT_W/bin/ranlib.exe" \
    -DCMAKE_RC_COMPILER="$GNAT_W/bin/windres.exe" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$INST" \
    -DLLVM_TARGETS_TO_BUILD=X86 \
    -DLLVM_TARGET_ARCH=x86_64 \
    -DLLVM_DEFAULT_TARGET_TRIPLE=x86_64-pc-windows-gnu \
    -DLLVM_ENABLE_PROJECTS= \
    -DLLVM_ENABLE_ASSERTIONS=OFF \
    -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_DOCS=OFF \
    -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_UTILS=OFF \
    -DLLVM_BUILD_TOOLS=OFF \
    -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_LIBXML2=OFF \
    -DLLVM_ENABLE_TERMINFO=OFF -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_LIBPFM=OFF \
    -DLLVM_ENABLE_BINDINGS=OFF -DLLVM_ENABLE_OCAMLDOC=OFF \
    -DLLVM_ENABLE_WARNINGS=OFF
fi

"$CMAKE" --build "$BLD" -j "$JOBS"
"$CMAKE" --build "$BLD" -j "$JOBS" --target llvm-config
"$CMAKE" --install "$BLD" --prefix "$INST"
cp "$BLD/bin/llvm-config.exe" "$INST/bin/"
"$INST/bin/llvm-config.exe" --version --host-target --components | head -c 400; echo
