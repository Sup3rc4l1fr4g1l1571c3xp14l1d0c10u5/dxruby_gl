#!/bin/sh
# run_make.sh - CMake build for dxruby_gl (macOS / Linux, repository root)
# The dylib/so is written to ext/dxruby_gl/ (see ext/dxruby_gl/CMakeLists.txt).
#
# Prerequisites: cmake, a C/C++ compiler (Xcode CLT on macOS),
# vendored sources (script/fetch_vendor.sh), Ruby + ffi gem for tests.
set -eu

SRC_DIR="$(cd "$(dirname "$0")/../ext/dxruby_gl" && pwd)"
BUILD_DIR="$SRC_DIR/build"

cmake -S "$SRC_DIR" -B "$BUILD_DIR" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_POLICY_VERSION_MINIMUM=3.5
cmake --build "$BUILD_DIR"
