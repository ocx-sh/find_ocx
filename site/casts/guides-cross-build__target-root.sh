#!/usr/bin/env bash
# cast: true
# doc: guides-cross-build/target-root
# title: Cross-build against a package for another platform
# description: Configure with a toolchain file that installs a linux/arm64 package, and list the program the project found in it.

set -euo pipefail

# region setup
mkdir cmake
cp "$FIND_OCX_ROOT/Findocx.cmake" "$FIND_OCX_ROOT/ocx.cmake" cmake/
cp "$FIND_OCX_ROOT/examples/cross_build"/{CMakeLists.txt,toolchain.cmake} .
PATH="$(dirname "$CAST_OCX"):$PATH"
# endregion setup

# region cast
cmake -S . -B build -DCMAKE_TOOLCHAIN_FILE=toolchain.cmake

ls "$(sed -n 's/^TARGET_FZF:FILEPATH=//p' build/CMakeCache.txt)"
# endregion cast

# Verification: the program is under the OCX_HOME store, not on the host.
bin=$(sed -n 's/^TARGET_FZF:FILEPATH=//p' build/CMakeCache.txt)
test -f "$bin"
case "$bin" in "$HOME"/.ocx/*) ;; *) echo "program $bin is not under the store" >&2; exit 1;; esac
