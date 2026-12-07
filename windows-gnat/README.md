# Bootstrapping Rust 1.90.0 on Windows with GNAT Pro only

This directory builds a working Rust 1.90.0 toolchain (rustc, std, cargo, rustdoc) for
**x86_64-pc-windows-gnu** from source, starting from **mrustc** (a Rust compiler written in
C++), where every compile and link step is done by the **GNAT Pro 26.1 / GNAT Pro C++ 26.1**
toolchain (GCC 14.3.1, mingw-w64). No prebuilt Rust compiler, MSVC, MSYS2 or clang is used.

It lives in the `windows-gnat/` directory of an mrustc fork. The mrustc changes it needs are
committed in that fork (described in [SOURCES.md](SOURCES.md), item list under *Local
modifications*), and also kept as [patches/mrustc-gnat-windows.patch](patches/mrustc-gnat-windows.patch)
for applying onto upstream mrustc `a183c7b`.

```
GNAT g++ ──> mrustc, minicargo, minipatch
mrustc   ──> std 1.90 ──> rustc 1.90 + cargo 1.90        (build/stage1, LLVM 20.1.8 built by GNAT)
rustc    ──> x.py stage 1 ──> x.py stage 2 + rustdoc + cargo   (build/x/x86_64-pc-windows-gnu/stage2)
```

## Requirements

| Tool | Used for | Notes |
|---|---|---|
| GNAT Pro 26.1 + GNAT Pro C++ 26.1 | all C/C++ compiling and linking | default `C:\GNATPRO\26.1` (set `GNAT_DIR` otherwise). Its zlib (inside the AWS library) is used for mrustc |
| Git for Windows | `bash`, `git`, `curl`, `tar`, `sha256sum` | all scripts are bash scripts; run them from Git Bash |
| GNU make (any 4.x on `PATH`) | drives the CMake and LLVM builds | runs GNAT tools only |
| CMake **3.13 or newer** (3.15.7 tested) | configures the CMake 4.2.0 build | LLVM 20 needs CMake ≥ 3.20, so the kit builds CMake 4.2.0 from source with GNAT first; set `CMAKE_BOOT` to your cmake.exe |
| Python 3, 32- or 64-bit (3.14.2 32-bit and 3.14.7 64-bit tested) | LLVM's configure step and `x.py` | compiles nothing; set `PYTHON` to pick an interpreter |
| Disk | | about 30 GB for sources and build trees (this machine: 21 GB under `build/` after all steps and retries) |

Two source tarballs are needed (both are checked against SHA-256 values in
[scripts/fetch-sources.sh](scripts/fetch-sources.sh); origins in [SOURCES.md](SOURCES.md)):

- `rustc-1.90.0-src.tar.xz` from https://static.rust-lang.org/dist/ (includes LLVM and all vendored crates)
- `cmake-4.2.0.tar.gz` from https://github.com/Kitware/CMake/releases/tag/v4.2.0

On a machine without internet access, copy both files into `windows-gnat/sources/dl/`
before starting; nothing is downloaded when they are already there.

**The checkout path must not contain spaces.** If it does, make a junction and work through it:

```
mklink /J C:\rb "C:\path with spaces\mrustc"
```

and then also put the LLVM install outside the junction (see *Settings*).

## Quick start

From Git Bash:

```bash
git clone https://github.com/smallrussian/mrustc.git /c/rb/mrustc
cd /c/rb/mrustc/windows-gnat
CMAKE_BOOT="C:/Program Files/CMake/bin/cmake.exe" \
PYTHON="C:/Python314-32/python.exe" \
bash scripts/build-all.sh
```

`build-all.sh` runs the steps below in order. Each step can be run on its own, and most are
incremental, so after a failure fix the cause and run the same step (or `build-all.sh`) again.

## Steps

| # | Script | What it does |
|---|---|---|
| 1 | `fetch-sources.sh` | downloads (or finds in `sources/dl`), verifies and unpacks the rustc and CMake tarballs |
| 2 | `build-mrustc.sh` | builds `mrustc.exe`, `minicargo.exe`, `minipatch.exe` with GNAT g++ into `build/mrustc/bin` |
| 3 | `prepare-rustc-src.sh` | applies mrustc's `rustc-1.90.0-src.patch` to the rustc sources with `minipatch` |
| 4 | `make-gnat-compat.sh` | creates `build/gnat-compat/lib`: an empty `libpthread.a`, import libraries (GNAT `dlltool`) for Windows APIs that Rust links as `raw-dylib`, and GNAT import libraries under the names the `winapi` crate expects |
| 5 | `build-std.sh` | builds std 1.90 (core, alloc, std, panic_unwind, test) and mrustc's own proc_macro with mrustc |
| 6 | `smoke-test.sh` | compiles and runs `tests/smoke.rs` with mrustc (panics, threads, unwinding) |
| 7 | `build-cmake.sh` | CMake 4.2.0 from source with GNAT, configured by `CMAKE_BOOT` |
| 8 | `build-llvm.sh` | LLVM 20.1.8 (from the rustc tarball), X86 only, static, with GNAT |
| 9 | `build-rustc.sh` | rustc 1.90.0 with mrustc/minicargo, linked against that LLVM: `build/output-1.90.0/rustc.exe` |
| 10 | `stage1-verify.sh` | that rustc rebuilds std (and proc_macro) from source and runs the smoke test |
| 11 | `build-cargo.sh` | cargo 1.90.0 with mrustc (libcurl with Schannel and libgit2 compiled by GNAT gcc; no OpenSSL) |
| 12 | `stage1-cargo-verify.sh` | assembles `build/stage1` (bin/rustc.exe, bin/cargo.exe, std) and builds, runs and tests `tests/cargo-smoke` |
| 13 | `build-x.sh` | rustc's own build system: `x.py build --stage 2 compiler/rustc library src/tools/rustdoc src/tools/cargo` with `build/stage1` as the stage-0 toolchain |
| 14 | `stage2-verify.sh` | smoke test plus `tests/cargo-smoke` build/run/test, doc-tests included, with the x.py toolchain |

Measured on a 16-thread machine: the x.py steps take about 10 minutes for stage 1, 5 for
stage 2 and rustdoc, and 3.5 for cargo. The mrustc steps (5, 9, 11) take considerably longer.

## Result

| Path | Contents |
|---|---|
| `build/x/x86_64-pc-windows-gnu/stage2/bin` | `rustc.exe`, `rustdoc.exe`, `rustc_driver-*.dll`, `std-*.dll` |
| `build/x/x86_64-pc-windows-gnu/stage2/lib/rustlib/x86_64-pc-windows-gnu/lib` | std for the target |
| `build/x/x86_64-pc-windows-gnu/stage1-tools-bin/cargo.exe` | cargo |
| `build/stage1` | the mrustc-built rustc + cargo (stage 0 for x.py) |

To use the toolchain, keep `C:\GNATPRO\26.1\bin` on `PATH`: rustc links through GNAT
`gcc`, and `rustc_driver.dll` imports GNAT's `libgcc_s_seh-1.dll` (or copy that DLL next to
`rustc.exe`). Example:

```bash
export PATH="/c/GNATPRO/26.1/bin:$PATH"
S2=build/x/x86_64-pc-windows-gnu/stage2
RUSTC=$S2/bin/rustc.exe RUSTDOC=$S2/bin/rustdoc.exe \
  build/x/x86_64-pc-windows-gnu/stage1-tools-bin/cargo.exe build --release
```

## Settings

Set in the environment or in `windows-gnat/local.env` (plain `NAME=value` lines, sourced by
every script, not tracked; a variable set in the environment wins over `local.env`):

| Variable | Default | Meaning |
|---|---|---|
| `GNAT_DIR` | `C:/GNATPRO/26.1` | GNAT Pro install |
| `CMAKE_BOOT` | `cmake` | CMake ≥ 3.13 that configures the CMake 4.2.0 build |
| `PYTHON` | `python` | Python 3 for LLVM's configure and x.py |
| `LLVM_PREFIX` | `build/llvm-install` | LLVM install dir. Must be a real space-free directory, not reached through a junction (`llvm-config` reports its resolved path) |
| `CMAKE_PREFIX` | `build/cmake-install` | install dir of the CMake built in step 7 |
| `CMAKE` | `$CMAKE_PREFIX/bin/cmake.exe` | CMake used for LLVM (any ≥ 3.20 works) |
| `LLVM_BUILD_DIR` | `build/llvm` | LLVM build tree |
| `PARLEVEL`, `JOBS` | per script | parallel jobs for minicargo / make / x.py |

## Notes and known issues

- **GNAT runtime DLL.** The x.py-built `rustc_driver.dll` depends on `libgcc_s_seh-1.dll`
  from GNAT (see *Result*). cargo and programs built by the toolchain depend on Windows
  system DLLs only.
- **Link order fix.** GNAT's libgcc uses the win32 thread model; its `gthr-win32.o` needs
  `__mingwthr_key_dtor` from libmingw32, which rustc's windows-gnu link line puts before
  `-lgcc`. `build-x.sh` adds `-Clink-arg=-lmingw32 -Clink-arg=-lgcc` (via
  `RUSTFLAGS_BOOTSTRAP`/`RUSTFLAGS_NOT_BOOTSTRAP`). Do the same when building programs that
  link a static libstdc++.
- **x.py rebuilds the stage-2 sysroot on every run** and drops tools it was not asked to
  build, so build all stage-2 targets in one `build-x.sh` invocation (its default does).
- **Rebuilding mrustc** makes minicargo consider everything out of date; set
  `MINICARGO_IGNTOOLS=1` to keep existing outputs. Windows cannot replace a running `.exe`,
  so do not rebuild mrustc while a build is using it.
- **Stack size.** `mrustc.exe` is linked with a 512 MiB stack reserve; the Windows default
  (1 MiB) overflows on large crates such as `rustc_middle`.
- One vendored crate, `windows_x86_64_gnu`, still links the prebuilt import library it ships
  (`libwindows.0.5x.a`) rather than one generated with GNAT's `dlltool`.

## Provenance

[SOURCES.md](SOURCES.md) lists every source (URL, revision, SHA-256), every tool, and every
local change, with the reason for each.
