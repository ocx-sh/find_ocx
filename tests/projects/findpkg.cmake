# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# cmake -P: find_package(ocx) in script mode. OCX_MODULE_DIR holds Findocx.cmake.

list(PREPEND CMAKE_MODULE_PATH "${OCX_MODULE_DIR}")
find_package(ocx 0.7 REQUIRED)
message(
  STATUS
  "SCRIPT found=${ocx_FOUND} exe=${ocx_EXECUTABLE} version=${ocx_VERSION} source=${ocx_SOURCE}"
)
