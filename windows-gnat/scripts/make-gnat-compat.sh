#!/bin/bash
# Compatibility shims so GNAT Pro 26.1 (mingw-w64, win32 thread model) satisfies
# link requests made by mrustc and by rustc's x86_64-pc-windows-gnu target spec.
#
# libpthread.a (EMPTY):
#   mrustc passes `-pthread` (-> -lpthread) and rustc's windows_gnu target passes
#   `-l:libpthread.a` for static unwinding. Those exist for MSYS2-style toolchains
#   whose libgcc uses the posix thread model (winpthreads). GNAT's libgcc/libgcc_eh/
#   libatomic use the win32 thread model and reference no pthread_* symbols
#   (verified with `nm -u`), so an empty archive is correct. If anything ever does
#   need a pthread_* symbol, the link fails with an explicit undefined reference.
#
# Use: export LIBRARY_PATH="$ROOT/build/gnat-compat/lib"
set -euo pipefail
source "$(dirname "$0")/env.sh"
OUT="$ROOT/build/gnat-compat/lib"
mkdir -p "$OUT"
rm -f "$OUT/libpthread.a"
"$GNAT/bin/ar.exe" crs "$OUT/libpthread.a"   # empty archive
echo "OK: $OUT/libpthread.a"

# Import libraries for Rust 1.90 std's `#[link(kind = "raw-dylib")]` imports
# (library/std/src/sys/pal/windows/c.rs). raw-dylib means "no import library
# needed"; mrustc's C backend can't synthesise imports, and passes plain -l<name>.
# GNAT's mingw-w64 has no such import libs, so build exactly these with GNAT's
# own dlltool from .def files listing only the functions std imports.
# dlltool names its temporary objects after the output path unless given a prefix; under a
# deep checkout that exceeds MAX_PATH, so keep them short.
DLLTOOL_TMP="$(mktemp -d)"
trap 'rm -rf "$DLLTOOL_TMP"' EXIT
mkimplib() {  # <dll name> <lib base name> <exports...>
    local dll="$1" base="$2"; shift 2
    local def="$OUT/$base.def"
    { echo "LIBRARY $dll"; echo "EXPORTS"; printf '    %s\n' "$@"; } > "$def"
    "$GNAT/bin/dlltool.exe" -d "$def" -l "$OUT/lib$base.a" -m i386:x86-64 --temp-prefix "$DLLTOOL_TMP/t"
    echo "OK: $OUT/lib$base.a ($*)"
}
mkimplib bcryptprimitives.dll bcryptprimitives ProcessPrng
mkimplib api-ms-win-core-synch-l1-2-0.dll api-ms-win-core-synch-l1-2-0 \
    WaitOnAddress WakeByAddressSingle WakeByAddressAll

# ---- rustc's dependencies ----
VENDOR="$RUSTCSRC/vendor"

# (a) `windows-link` (used by the `windows` 0.61 family) declares every import as
#     `#[link(name = "<x>.dll", kind = "raw-dylib", modifiers = "+verbatim")]`, which
#     mrustc passes on as `-l<x>.dll`; GNU ld resolves that to `lib<x>.dll.a`.
#     Build one import library per DLL with GNAT's dlltool, listing every function the
#     vendored sources declare for it via `link!("<x>.dll" "<abi>" ["<link_name>"] fn <name>`.
RAW_CRATES="windows-0.61.3 windows-core-0.61.2 windows-result-0.3.4 windows-strings-0.4.2
            windows-future-0.2.1 windows-threading-0.1.0 windows-numerics-0.2.0 windows-collections-0.2.0"
DEFDIR="$ROOT/build/gnat-compat/rawdylib-defs"
rm -rf "$DEFDIR"; mkdir -p "$DEFDIR"
( cd "$VENDOR" && grep -rhoE 'link!\s*\(\s*"[^"]+" "[^"]+"( "[^"]+")? fn [A-Za-z0-9_]+' $RAW_CRATES ) |
awk -v dir="$DEFDIR" -F'"' '{
    dll = $2
    # link_name override is the third quoted string; otherwise the fn name
    if (NF >= 7) { name = $6 } else { n = split($NF, w, " "); name = w[n] }
    print name > (dir "/" dll ".syms")
}'
n=0
for syms in "$DEFDIR"/*.syms; do
    dll="$(basename "$syms" .syms)"
    def="$DEFDIR/$dll.def"
    { echo "LIBRARY \"$dll\""; echo "EXPORTS"; sort -u "$syms" | sed 's/^/    /'; } > "$def"
    "$GNAT/bin/dlltool.exe" -d "$def" -l "$OUT/lib$dll.a" -m i386:x86-64 --temp-prefix "$DLLTOOL_TMP/t"
    n=$((n+1))
done
echo "OK: $n raw-dylib import libraries (lib<x>.dll.a)"

# (b) `winapi` 0.3 links `-lwinapi_<x>`, served upstream by prebuilt archives in the
#     `winapi-x86_64-pc-windows-gnu` crate. Those are plain mingw-w64 import libraries
#     under another name: use GNAT's own mingw-w64 import library for each one instead.
MINGW_LIB="$GNAT/lib/gcc/x86_64-w64-mingw32/14.3.1"
n=0; missing=""
for f in "$VENDOR"/winapi-x86_64-pc-windows-gnu-0.4.0/lib/libwinapi_*.a; do
    base="$(basename "$f" .a)"; base="${base#libwinapi_}"
    if [[ -f "$MINGW_LIB/lib$base.a" ]]; then
        cp "$MINGW_LIB/lib$base.a" "$OUT/libwinapi_$base.a"; n=$((n+1))
    else
        missing+=" $base"
    fi
done
echo "OK: $n libwinapi_<x>.a from GNAT mingw-w64 import libs ($(wc -w <<<"$missing") not in GNAT, unused by rustc)"
