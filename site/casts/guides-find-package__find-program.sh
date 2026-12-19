#!/usr/bin/env bash
# cast: true
# doc: guides-find-package/find-program
# title: find_program does not search the package root
# description: Install a package with ROOT, watch find_program miss its binary, then point find_program at the root.

# Both configures succeed (find_program reports NOTFOUND, it does not fail).
# The verification asserts the NOTFOUND, then the hit.
set -euo pipefail

# region setup
mkdir cmake
cp "$FIND_OCX_ROOT/Findocx.cmake" "$FIND_OCX_ROOT/ocx.cmake" cmake/
cat > CMakeLists.txt <<'CMAKE'
cmake_minimum_required(VERSION 3.25...4.4)
project(find_program_demo LANGUAGES NONE)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ocx)

ocx_package(jq PACKAGES ocx.sh/jqlang/jq:1.8.2 ROOT)
message(STATUS "jq_ROOT is ${jq_ROOT}")

find_program(JQ_PLAIN jq NO_DEFAULT_PATH)
message(STATUS "find_program found: ${JQ_PLAIN}")
CMAKE
PATH="$(dirname "$CAST_OCX"):$PATH"
# endregion setup

# region cast
cmake -S . -B build

cat >> CMakeLists.txt <<'CMAKE'
find_program(JQ_EXE jq HINTS "${jq_ROOT}" "${jq_ROOT}/bin" NO_DEFAULT_PATH)
message(STATUS "with HINTS found: ${JQ_EXE}")
CMAKE

cmake -S . -B build
# endregion cast

# Verification: the first search missed, the hinted search hit a file under the package root.
out=$(cmake -S . -B check 2>&1)
grep -q 'find_program found: JQ_PLAIN-NOTFOUND' <<<"$out"
hit=$(sed -n 's/^-- with HINTS found: //p' <<<"$out")
test -x "$hit"
