#!/bin/bash
# Build and run the std smoke tests with the GNAT-built mrustc + std.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$ROOT_W"; mkdir -p build/tests
mrustc.exe "$MRUSTC_SRC/samples/hello.rs" -o build/tests/hello.exe -L "$OUTDIR" -C panic=unwind --edition 2021 > build/tests/hello.log 2>&1
./build/tests/hello.exe
mrustc.exe tests/smoke.rs -o build/tests/smoke.exe -L "$OUTDIR" -O -C panic=unwind --edition 2021 > build/tests/smoke.log 2>&1
./build/tests/smoke.exe
