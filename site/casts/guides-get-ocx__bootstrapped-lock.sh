#!/usr/bin/env bash
# cast: at-release
# release_doc: guides-get-ocx/bootstrapped-lock
# title: Write the first lock with a downloaded ocx
# description: With no ocx on PATH, ask for the download, then run ocx lock with the path the configure printed.

# Recorded at release: the default download needs ocx 0.7.0 in the embedded snapshot.
# The recorder and the ctest registration skip every script whose header is not "# cast: true".
set -euo pipefail

# region setup
mkdir cmake
cp "$FIND_OCX_ROOT/Findocx.cmake" "$FIND_OCX_ROOT/ocx.cmake" cmake/
cp "$FIND_OCX_ROOT/examples/tutorial/ocx.toml" .
cat > CMakeLists.txt <<'CMAKE'
cmake_minimum_required(VERSION 3.25...4.4)
project(first_lock LANGUAGES NONE)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ocx)

ocx_bootstrap()
message(STATUS "ocx ${ocx_VERSION} at ${ocx_EXECUTABLE} (${ocx_SOURCE})")
ocx_project(dev)
CMAKE
# endregion setup

set +e
# region cast
cmake -S . -B build 2>&1 | tee first.log

"$(sed -n 's/^-- ocx [0-9.]* at \(.*\) (download)$/\1/p' first.log)" lock

cmake -S . -B build
# endregion cast
set -e
