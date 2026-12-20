#!/usr/bin/env bash
# cast: true
# doc: guides-offline-and-frozen/frozen-offline
# title: Configure and build offline
# description: Fill the ocx store with the online preset, then configure and build with the offline preset and no network.

# The setup stands in for an earlier online session. The verification repeats the offline run with every network route dead.
set -euo pipefail

# region setup
mkdir cmake
cp "$FIND_OCX_ROOT/Findocx.cmake" "$FIND_OCX_ROOT/ocx.cmake" cmake/
cp "$FIND_OCX_ROOT/examples/offline"/{CMakeLists.txt,CMakePresets.json,data.json,ocx.toml,ocx.lock} .
PATH="$(dirname "$CAST_OCX"):$PATH"
# endregion setup

# region cast
cmake --preset online
cmake --build build/online

cmake --preset offline
cmake --build build/offline
# endregion cast

# Verification: the same offline configure and build pass with every route to the network dead.
rm -rf build/offline
dead=http://127.0.0.1:9
HTTP_PROXY=$dead HTTPS_PROXY=$dead http_proxy=$dead https_proxy=$dead cmake --preset offline
HTTP_PROXY=$dead HTTPS_PROXY=$dead http_proxy=$dead https_proxy=$dead cmake --build build/offline
