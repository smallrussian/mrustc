# Source provenance

All third-party sources used by this bootstrap, where they came from, and how they were verified.
Fetched 2026-12-04 with Git for Windows (`git`, `curl`); fetch tools are not used for any compile/link step.

| Component | Origin | Revision / file | Verification | Local path |
|---|---|---|---|---|
| mrustc (Rust compiler in C++) | https://github.com/thepowersgang/mrustc.git (branch `master`) | commit `a183c7b4726bbc1af1a853172ee52cf107b6af63` (2026-11-28, "Merge pull request #414 … item_size_reduction_PointerWrap") | git commit hash | `sources/mrustc/` |
| Rust 1.90.0 source tarball | https://static.rust-lang.org/dist/rustc-1.90.0-src.tar.xz | `rustc-1.90.0-src.tar.xz` (272,348,992 bytes) | SHA-256 `6bfeaddd90ffda2f063492b092bfed925c4b8c701579baf4b1316e021470daac`, matches https://static.rust-lang.org/dist/rustc-1.90.0-src.tar.xz.sha256 | `sources/dl/`, extracted to `sources/rustc-1.90.0-src/` |
| CMake 4.2.0 source tarball (fetched 2026-12-07) | https://github.com/Kitware/CMake/releases/download/v4.2.0/cmake-4.2.0.tar.gz | `cmake-4.2.0.tar.gz` (12,339,099 bytes) | SHA-256 `4104e94657d247c811cb29985405a360b78130b5d51e7f6daceb2447830bd579`, matches `cmake-4.2.0-SHA-256.txt` from the same release | `sources/dl/`, extracted to `sources/cmake-4.2.0/` |

Notes
- Extraction of the tarball reported 4 failed symlinks under `src/llvm-project/clang/test/Driver/Inputs/basic_cross_linux_tree/` (clang test fixtures; not used by the build).
- Not yet verified: GPG signature (`.asc`) of the tarball.

## Toolchain (not fetched)

| Component | Location | Version |
|---|---|---|
| GNAT Pro + GNAT Pro C++ | `C:\GNATPRO\26.1` | GCC 14.3.1 20250925 (for GNAT Pro 26.1 20260106), target `x86_64-w64-mingw32`, mingw-w64 v12, msvcrt CRT, win32 threads, SEH |
| CMake (build-file generator only) | `CMAKE_BOOT`, any CMake >= 3.13 | not GNAT; generates makefiles, compiles nothing. `scripts/build-cmake.sh` uses it to configure CMake 4.2.0 from source (built by GNAT), which then configures LLVM 20 (needs >= 3.20). Tested with CMake 3.15.7 (`cmake-3.15.7-win64-x64.zip`, SHA-256 `d5c691fd40ba84983a05e205d1db810adf77b90ca76106a27821e9e9405bc31b`, from the Kitware v3.15.7 GitHub release) |
| GNU Make (drives the CMake and LLVM builds) | on `PATH` (here 4.4.1 from Chocolatey) | not GNAT; runs GNAT `gcc`/`g++`/`ar` only. Any GNU make 4.x works |
| Python 3, 32- or 64-bit (LLVM configure, `x.py`) | `PYTHON`, else `python` on `PATH` | not GNAT; compiles nothing. Launches rustc's bootstrap tool, which is itself compiled by the stage-1 rustc/cargo. Tested with 3.14.7 (64-bit) and 3.14.2 32-bit (`python-3.14.2-embed-win32.zip` from python.org, SHA-256 `a31deddf36d97ef9d6142fc919dd3e3884912563419629e58dacbc5a086f4e76`) |
| zlib (for mrustc) | `C:\GNATPRO\26.1\lib\aws.static\libaws.a`, header `include\aws.static\zlib.h` | bundled with GNAT Pro AWS |

## Local modifications

All local changes are kept in this repository; the fetched sources are otherwise unmodified.

| File | Applies to | Purpose |
|---|---|---|
| mrustc changes: committed in the fork https://github.com/smallrussian/mrustc on top of upstream `a183c7b`; the same diff is `patches/mrustc-gnat-windows.patch` | mrustc @ `a183c7b` | (1) `src/trans/codegen_c.cpp`: escape `\`, quotes and whitespace when writing GCC `@response` files — libiberty treats `\` as an escape, so Windows paths were mangled (`D:\x\y.c` -> `D:xy.c`). (2) `tools/minipatch/main.cpp`: binary-mode I/O so patched Rust sources keep LF line endings. (3) `tools/common/path.{h,cpp}`: `X:\...` is an absolute path on Windows. (4) `src/trans/target.cpp`: `target_abi` empty for windows-gnu (was `llvm`, which selects LLVM-mingw/libunwind paths); `-Wa,-mbig-obj` for mingw targets (COFF section limit). (5) `src/hir/from_ast.cpp`: `sized` lang item optional (`#![no_core]` crate `library/windows_targets`). (6) `src/macro_rules/{eval,mod}.cpp`: C-string literals (`c"..."`) accepted as macro `expr`/`literal` fragments. (7) `src/hir_expand/static_borrow_constants.cpp`: insert all promoted statics before evaluating any (evaluation order followed a pointer-keyed map). (8) `src/hir_conv/constant_evaluation.cpp`: `size_of_val`/`align_of_val` intrinsics in const-eval. (9) `src/mir/cleanup.cpp`: a `*mut T` constant pointing into an immutable static is rebuilt as `&T -> *const T -> *mut T` (was an invalid `&mut` borrow). (10) `src/trans/codegen_c.cpp`: on mingw, weak-linkage functions are emitted as strong symbols and weak data (vtables, type ids) as `__attribute__((selectany))` — GNU ld on PE/COFF never resolves a reference from another object to a weak definition. (11) `tools/minicargo/build.cpp`: depfile parser keeps the `:` of a Windows drive letter (`D:\...`). (12) `tools/minicargo/manifest.cpp`: accept link modifiers in `cargo:rustc-link-lib=static:-bundle=...` (rustc_llvm emits this for `pthread` on windows-gnu). (13) `src/resolve/common.cpp`: extern-prelude crate names resolve in 2015-edition relative paths too (as in rustc >= 1.30; `libloading` calls `windows_targets::link!` from a submodule). (14) `src/parse/root.cpp`: `mod foo;` inside an `include!`d file resolves relative to the included file's directory (rustc `expand_include` semantics; `windows-sys 0.52` uses `include!("Windows/mod.rs")`). (15) `src/hir_typeck/expr_cs.cpp`: an integer literal cast to a raw pointer is left to integer defaulting (`i32`) instead of forced to `usize`, so `-1 as *mut T` type-checks (`windows 0.61`). (16) `tools/minicargo/manifest.cpp`: a dependency with `workspace = true` keeps its own `features` (added to the workspace's list) and `optional`, as cargo does; minicargo dropped them (`cargo-credential-wincred` needs `Win32_Security_Credentials` on `windows-sys`). |
| `build/gnat-compat/lib/lib<x>.dll.a` (373, `scripts/make-gnat-compat.sh`, GNAT `dlltool`) | rustc link | Import libraries for `windows-link`'s `raw-dylib` imports (`windows` 0.61 family), generated from the `link!("<x>.dll" ... fn <name>)` declarations in the vendored sources. |
| `build/gnat-compat/lib/libwinapi_<x>.a` (247, same script) | rustc link | Copies of GNAT's own mingw-w64 import libraries under the names `winapi` 0.3 links; replaces the prebuilt archives of the vendored `winapi-x86_64-pc-windows-gnu` crate. |
| `sources/mrustc/rustc-1.90.0-src.patch` (upstream, unmodified) | rustc-1.90.0-src | mrustc's own 5-file compatibility patch, applied with the GNAT-built `minipatch`. |
| `overrides/stable-1.90.0-windows/` | minicargo build-script overrides | Windows (x86_64-pc-windows-gnu) equivalents of mrustc's `stable-1.90.0-linux` overrides (upstream has none for 1.90 Windows). |
| `build/gnat-compat/lib/libpthread.a` (generated by `scripts/make-gnat-compat.sh`) | link step | Empty archive. GNAT's libgcc uses the win32 thread model and needs no pthread symbols; satisfies `-pthread` / `-l:libpthread.a` link requests. |
| `build/gnat-compat/lib/libbcryptprimitives.a`, `libapi-ms-win-core-synch-l1-2-0.a` (same script, GNAT `dlltool`) | link step | Import libraries for std's `raw-dylib` imports (`ProcessPrng`; `WaitOnAddress`, `WakeByAddressSingle`, `WakeByAddressAll`), which GNAT's mingw-w64 doesn't ship. |

LLVM 20.1.8 is built from the tarball's own `src/llvm-project` (no extra download) by `scripts/build-llvm.sh`: X86 target only, static libs, no zlib/zstd/libxml2, installed to `D:\rustboot-llvm` (a real space-free directory: `llvm-config` resolves the junction and rustc's build script splits its flags on whitespace).

Build path: the kit directory must have no spaces in its path; a junction to a space-free name works (scripts use the path as given, see `scripts/env.sh`). LLVM must then be installed to a real space-free directory (`LLVM_PREFIX`).

## Results (stage 1)

| Artifact | Built by | Verified by |
|---|---|---|
| `build/output-1.90.0/rustc.exe` (rustc 1.90.0, LLVM 20.1.8) | mrustc + GNAT (`scripts/build-rustc.sh`) | `scripts/stage1-verify.sh`: rebuilds std from source, runs `tests/smoke.rs` |
| `build/output-1.90.0/cargo.exe` (cargo 1.90.0; libcurl 8.14.1 + Schannel, libgit2 1.9.1, compiled with GNAT gcc) | mrustc + GNAT (`scripts/build-cargo.sh`) | `scripts/stage1-cargo-verify.sh`: builds, runs and tests `tests/cargo-smoke` |
| `build/stage1/` (standard toolchain layout: `bin/`, `lib/rustlib/x86_64-pc-windows-gnu/lib/`) | `scripts/stage1-cargo-verify.sh` | — |

| `build/x/x86_64-pc-windows-gnu/stage1/` (x.py stage 1: rustc 1.90.0 compiled by the mrustc-built rustc) | `scripts/build-x.sh build --stage 1 library` (`config/bootstrap.toml`) | runs `tests/smoke.rs` |
| `build/x/x86_64-pc-windows-gnu/stage2/` (x.py stage 2: rustc + rustdoc 1.90.0 compiled by x.py stage 1) | `scripts/build-x.sh` (default: `build --stage 2 compiler/rustc library src/tools/rustdoc src/tools/cargo`) | `scripts/stage2-verify.sh`: smoke test; builds, runs and tests `tests/cargo-smoke` incl. doc-tests |
| `build/x/x86_64-pc-windows-gnu/stage1-tools-bin/cargo.exe` (cargo 1.90.0 compiled by x.py stage 1; libcurl + Schannel, libgit2 via GNAT gcc) | same run | `scripts/stage2-verify.sh` drives `tests/cargo-smoke` with it |

As x.py does by default, the stage-2 tools (rustdoc, cargo) are compiled by the x.py stage-1 compiler, the same compiler that compiles the stage-2 rustc; `stage1-tools*` is named after that build compiler.

x.py notes: the stage-0 toolchain is `build/stage1` (same 1.90 release, so bootstrap runs as a "local rebuild": no `--cfg bootstrap`); LLVM is the external GNAT-built one; C/C++ and linking use GNAT `gcc`/`g++`/`ar`. `build-x.sh` adds `-Clink-arg=-lmingw32 -Clink-arg=-lgcc` because GNAT's win32-thread-model `libgcc` (`gthr-win32.o`, pulled in by the static libstdc++ in `rustc_driver.dll`) needs `__mingwthr_key_dtor` from `libmingw32`, which rustc's windows-gnu link line puts before `-lgcc`. The resulting `rustc_driver.dll` imports GNAT's `libgcc_s_seh-1.dll` (keep `C:\GNATPRO\26.1\bin` on `PATH`, or copy that DLL next to `rustc.exe`).
