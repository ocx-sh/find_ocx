# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Example: the tutorial project (site/pages/tutorial.md). It expects ocx.cmake
# and Findocx.cmake in a cmake/ directory next to this file and an ocx.lock
# written by `ocx lock`. `task test:examples` copies the two module files there.

# region full
cmake_minimum_required(VERSION 3.25...4.4)
project(hello_jq LANGUAGES NONE)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ocx)

ocx_bootstrap()
ocx_project(dev)

add_custom_target(show_jq ALL COMMAND ${dev_EXEC} jq --version VERBATIM)
# endregion
