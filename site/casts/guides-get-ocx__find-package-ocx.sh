#!/usr/bin/env bash
# cast: true
# doc: guides-get-ocx/find-package-ocx
# title: find_package(ocx) finds the ocx you installed
# description: find_package(ocx) does not download, so it fails with no ocx on PATH and prints the source when ocx is there.

# Error cast: the region runs with errexit off because the first configure must fail.
# The verification repeats that configure and asserts status and message.
set -euo pipefail

# region setup
mkdir -p cmake bin
cp "$FIND_OCX_ROOT/Findocx.cmake" "$FIND_OCX_ROOT/ocx.cmake" cmake/
cp "$FIND_OCX_ROOT/examples/find_package/CMakeLists.txt" .
ln -s "$CAST_OCX" bin/ocx
# endregion setup

set +e
# region cast
cmake -S . -B build

PATH="$PWD/bin:$PATH" cmake -S . -B build
# endregion cast
set -e

# Verification: no ocx fails with status 1, and the second configure reports the source path.
rc=0
out=$(cmake -S . -B check 2>&1) || rc=$?
test "$rc" -eq 1
grep -q "ocx" <<<"$out"
out=$(PATH="$PWD/bin:$PATH" cmake -S . -B check2 2>&1)
grep -qE "example: ocx [0-9][0-9.]* at .*bin/ocx \(path\)" <<<"$out"
