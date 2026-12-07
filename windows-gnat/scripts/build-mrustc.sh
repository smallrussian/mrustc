#!/bin/bash
# Build mrustc, minicargo and minipatch using ONLY the GNAT Pro 26.1 toolchain
# (g++/gcc/ar from C:\GNATPRO\26.1\bin). Replaces mrustc's GNU-make Makefiles.
#
# zlib: taken from GNAT Pro's own AWS static library (libaws.a contains the
#       zlib objects; zlib.h is in include/aws.static).
#
# Usage: scripts/build-mrustc.sh [-j N]
set -euo pipefail

source "$(dirname "$0")/env.sh"
SRC="$(cygpath -u "$MRUSTC_SRC")"   # the enclosing mrustc checkout (see env.sh)
OUT="$ROOT/build/mrustc"
JOBS="${NUMBER_OF_PROCESSORS:-4}"
[[ "${1:-}" == "-j" ]] && JOBS="$2"

CXX="$GNAT/bin/g++.exe"
AR="$GNAT/bin/ar.exe"
CXXFLAGS=(-g -O2 -std=c++14 -Wall -Wno-pessimizing-move -Wno-misleading-indentation
          -Werror=return-type -Werror=switch)
ZLIB_INC="$GNAT/include/aws.static"
ZLIB_LIB=(-L"$GNAT/lib/aws.static" -laws)

mkdir -p "$OUT/bin" "$OUT/obj"

# compile <srcroot> <objroot> <extra flags...> -- <files...>
compile() {
    local sroot="$1" oroot="$2"; shift 2
    local flags=()
    while [[ "$1" != "--" ]]; do flags+=("$1"); shift; done; shift
    printf '%s\n' "$@" | xargs -P "$JOBS" -I{} bash -c '
        set -e
        src="$1/{}"; obj="$2/{}"; obj="${obj%.cpp}.o"
        if [[ ! -f "$obj" || "$src" -nt "$obj" ]]; then
            mkdir -p "$(dirname "$obj")"
            echo "[CXX] {}"
            "$0" "${@:3}" -c "$src" -o "$obj"
        fi' "$CXX" "$sroot" "$oroot" "${CXXFLAGS[@]}" "${flags[@]}"
}

GIT_HASH=$(git -C "$SRC" show -s --pretty=%H --no-show-signature)
GIT_SHORT=$(git -C "$SRC" show -s --pretty=%h --no-show-signature)
GIT_BRANCH=$(git -C "$SRC" symbolic-ref -q --short HEAD || echo detached)
GIT_DIRTY=$(git -C "$SRC" diff-index --quiet HEAD && echo 0 || echo 1)
BUILD_TIME=$(date -u +"%a, %e %b %Y %T +0000")

# ---- common_lib ----
cd "$SRC/tools/common"
COMMON=(toml.cpp path.cpp debug.cpp jobserver.cpp)
compile "$SRC/tools/common" "$OUT/obj/common" -- "${COMMON[@]}"
COMMON_OBJS=()
for f in "${COMMON[@]}"; do COMMON_OBJS+=("$OUT/obj/common/${f%.cpp}.o"); done
rm -f "$OUT/bin/common_lib.a"
"$AR" crs "$OUT/bin/common_lib.a" "${COMMON_OBJS[@]}"

# ---- mrustc ----
cd "$SRC/src"
mapfile -t MSRC < <(find . -name '*.cpp' | sed 's#^\./##' | grep -v '^version\.cpp$' | sort)
compile "$SRC/src" "$OUT/obj/mrustc" -I"$SRC/src/include" -I"$SRC/src" -I"$SRC/tools/common" -I"$ZLIB_INC" -- "${MSRC[@]}"
# version.cpp always rebuilt (carries git hash + build time)
echo "[CXX] version.cpp"
"$CXX" "${CXXFLAGS[@]}" -I"$SRC/src/include" -I"$SRC/src" -I"$SRC/tools/common" \
    -DVERSION_GIT_FULLHASH="\"$GIT_HASH\"" -DVERSION_GIT_BRANCH="\"$GIT_BRANCH\"" \
    -DVERSION_GIT_SHORTHASH="\"$GIT_SHORT\"" -DVERSION_BUILDTIME="\"$BUILD_TIME\"" \
    -DVERSION_GIT_ISDIRTY=$GIT_DIRTY -c version.cpp -o "$OUT/obj/mrustc/version.o"
LIBOBJS=()
for f in "${MSRC[@]}" version.cpp; do [[ "$f" == main.cpp ]] || LIBOBJS+=("$OUT/obj/mrustc/${f%.cpp}.o"); done
rm -f "$OUT/bin/mrustc.a"
"$AR" crs "$OUT/bin/mrustc.a" "${LIBOBJS[@]}"
echo "[LINK] mrustc.exe"
# 512 MiB stack reserve: the Windows default (1 MiB) overflows on deep recursion in
# large crates such as rustc_middle (Linux mrustc runs with an 8 MiB+ main stack).
"$CXX" -g -Wl,--stack,536870912 -o "$OUT/bin/mrustc.exe" "$OUT/obj/mrustc/main.o" \
    -Wl,--whole-archive "$OUT/bin/mrustc.a" "$OUT/bin/common_lib.a" -Wl,--no-whole-archive \
    "${ZLIB_LIB[@]}"

# ---- minicargo ----
cd "$SRC/tools/minicargo"
MC=(main.cpp manifest.cpp repository.cpp cfg.cpp build.cpp jobs.cpp file_timestamp.cpp os.cpp
    resolve_0minicargo.cpp resolve_cargo.cpp)
compile "$SRC/tools/minicargo" "$OUT/obj/minicargo" -I"$SRC/tools/common" -- "${MC[@]}"
echo "[LINK] minicargo.exe"
MC_OBJS=()
for f in "${MC[@]}"; do MC_OBJS+=("$OUT/obj/minicargo/${f%.cpp}.o"); done
"$CXX" -g -o "$OUT/bin/minicargo.exe" "${MC_OBJS[@]}" "$OUT/bin/common_lib.a"

# ---- minipatch (replacement for `patch`) ----
cd "$SRC/tools/minipatch"
compile "$SRC/tools/minipatch" "$OUT/obj/minipatch" -I"$SRC/tools/common" -- main.cpp
echo "[LINK] minipatch.exe"
"$CXX" -g -o "$OUT/bin/minipatch.exe" "$OUT/obj/minipatch/main.o" "$OUT/bin/common_lib.a"

echo "OK: $OUT/bin"
