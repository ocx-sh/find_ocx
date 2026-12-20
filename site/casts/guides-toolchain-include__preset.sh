#!/usr/bin/env bash
# cast: true
# doc: guides-toolchain-include/preset
# title: An unedited project finds ocx tools through a preset
# description: Configure the toolchain example with a preset whose include file names two groups, and print where jq and Python3 came from.

set -euo pipefail

# region setup
mkdir cmake
cp "$FIND_OCX_ROOT/examples/toolchain"/{CMakeLists.txt,CMakePresets.json,ocx.toml,ocx.lock} .
cp "$FIND_OCX_ROOT/examples/toolchain/cmake"/*.cmake cmake/
cp "$FIND_OCX_ROOT/ocx.cmake" cmake/
PATH="$(dirname "$CAST_OCX"):$PATH"
# endregion setup

# region cast
cmake --preset default
# endregion cast

# Verification: jq comes from the project link directory, Python3 from the store.
# CMake prints physical paths; on macOS the temp directory is a symlink.
out=$(cmake --preset default --fresh 2>&1)
grep -q "example: jq at $(pwd -P)/.ocx/toolchain/" <<<"$out"
grep -q "example: Python3 at $(cd "$HOME" && pwd -P)/.ocx/" <<<"$out"
