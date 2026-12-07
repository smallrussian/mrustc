# Common environment for the GNAT-only Rust bootstrap. Source from other scripts.
#
# ROOT is the kit directory (the parent of scripts/): sources/ and build/ live under it.
# Its path must not contain spaces (the space breaks cmd.exe / gcc response-file quoting in
# several layers); if your checkout path has one, create a junction and run through it:
#   mklink /J C:\rb "C:\path with spaces\mrustc"
#
# Overridable (environment or local.env): GNAT_DIR (default C:/GNATPRO/26.1), MRUSTC_SRC,
# LLVM_PREFIX, CMAKE_PREFIX.
_ENV_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOT="$_ENV_DIR"
ROOT_W="$(cygpath -m "$ROOT")"   # (not pwd -W: that resolves junctions)
case "$ROOT_W" in *" "*)
    echo "error: kit path '$ROOT_W' contains a space; use a junction (see scripts/env.sh)" >&2
    return 1 2>/dev/null || exit 1;;
esac
# Optional per-machine settings (not tracked), e.g. LLVM_PREFIX=D:/llvm-20. A variable already
# set in the environment wins over local.env.
if [[ -f "$ROOT/local.env" ]]; then
    _ENV_SAVED="$(declare -p GNAT_DIR MRUSTC_SRC LLVM_PREFIX CMAKE_PREFIX CMAKE_BOOT PYTHON CMAKE 2>/dev/null || true)"
    source "$ROOT/local.env"
    eval "$_ENV_SAVED"
fi
GNAT_W="${GNAT_DIR:-C:/GNATPRO/26.1}"
GNAT="$(cygpath -u "$GNAT_W")"

export RUSTC_VERSION=1.90.0
export MRUSTC_TARGET_VER=1.90
export RUSTC_TARGET=x86_64-pc-windows-gnu

# mrustc sources: the enclosing mrustc checkout when this kit is its windows-gnat/ directory,
# else sources/mrustc (an upstream clone with the changes applied).
if [[ -z "${MRUSTC_SRC:-}" ]]; then
    if [[ -f "$ROOT/../src/main.cpp" && -d "$ROOT/../tools/minicargo" ]]; then
        MRUSTC_SRC="$(cygpath -m "$(cd "$ROOT/.." && pwd)")"
    else
        MRUSTC_SRC="$ROOT_W/sources/mrustc"
    fi
fi

# LLVM and CMake install prefixes. They must be real, space-free directories (not reached
# through a junction): llvm-config reports its resolved location and rustc's build script
# splits its flags on whitespace.
LLVM_PREFIX="${LLVM_PREFIX:-$ROOT_W/build/llvm-install}"
CMAKE_PREFIX="${CMAKE_PREFIX:-$ROOT_W/build/cmake-install}"
LLVM_CONFIG="$LLVM_PREFIX/bin/llvm-config.exe"

# GNAT Pro first on PATH; mrustc picks its C compiler from CC_<triple>.
export PATH="$GNAT/bin:$ROOT/build/mrustc/bin:$PATH"
export CC_x86_64_w64_mingw32="$GNAT_W/bin/gcc.exe"
export CC="$GNAT_W/bin/gcc.exe"
export CXX="$GNAT_W/bin/g++.exe"
export AR="$GNAT_W/bin/ar.exe"
# Empty libpthread.a shim + import libraries (see scripts/make-gnat-compat.sh)
export LIBRARY_PATH="$ROOT_W/build/gnat-compat/lib"

RUSTCSRC="$ROOT_W/sources/rustc-$RUSTC_VERSION-src"
VENDOR_DIR="$RUSTCSRC/vendor"
OVERRIDE_DIR="$ROOT_W/overrides/stable-$RUSTC_VERSION-windows"
OUTDIR="${OUTDIR_OVERRIDE:-$ROOT_W/build/output-$RUSTC_VERSION}"
MINICARGO="$ROOT_W/build/mrustc/bin/minicargo.exe"
PARLEVEL="${PARLEVEL:-1}"
MINICARGO_FLAGS=(--manifest-overrides "$MRUSTC_SRC/rustc-$RUSTC_VERSION-overrides.toml" --panic unwind)
if [[ "$PARLEVEL" != 1 ]]; then MINICARGO_FLAGS+=(-j "$PARLEVEL"); fi
