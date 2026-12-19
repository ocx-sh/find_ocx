#!/usr/bin/env bash
# cast: true
# doc: guides-add-a-tool/tool-typo
# title: A misspelled tool name
# description: Name a tool that the project does not bind, read the configure error that lists the real names, then fix the spelling.

# Error cast: the region runs with errexit off because the first configure must fail.
# The verification repeats that configure and asserts status and message.
set -euo pipefail

# region setup
mkdir cmake
cp "$FIND_OCX_ROOT/Findocx.cmake" "$FIND_OCX_ROOT/ocx.cmake" cmake/
cp "$FIND_OCX_ROOT/site/casts/fixtures/guides-add-a-tool__tool-typo"/* .
cp CMakeLists.txt CMakeLists.typo
PATH="$(dirname "$CAST_OCX"):$PATH"
ocx lock
# endregion setup

set +e
# region cast
cmake -S . -B build

sed -i.bak 's/TOOLS jqq/TOOLS jq/' CMakeLists.txt

cmake -S . -B build
# endregion cast
set -e

# Verification: the fix worked, and the typo fails with status 1 naming the typo and the real binding.
grep -q 'TOOLS jq)' CMakeLists.txt
test -f build/CMakeCache.txt
cp CMakeLists.typo CMakeLists.txt
rc=0
out=$(cmake -S . -B check 2>&1) || rc=$?
test "$rc" -eq 1
grep -q 'jqq' <<<"$out"
grep -q 'known bindings are: jq' <<<"$out"
