# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Example: configure, build and test with no network. The CMakeLists.txt does
# not change: the preset "offline" sets OCX_ARGS, which puts root flags on every
# ocx call. Build once online with the preset "online" to fill the ocx store.
# ocx.cmake and Findocx.cmake sit in cmake/, which `task test:examples` fills.
#
#   cmake --preset online && cmake --build build/online
#   cmake --preset offline && cmake --build build/offline && ctest --test-dir build/offline

cmake_minimum_required(VERSION 3.25...4.4)
project(ocx_example_offline LANGUAGES NONE)

enable_testing()

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ocx)

ocx_project(dev)
add_custom_target(
  validate
  ALL
  COMMAND ${dev_EXEC} jq -e ".greeting == \"hello\"" "${CMAKE_CURRENT_SOURCE_DIR}/data.json"
  VERBATIM
)
add_test(NAME jq_version COMMAND ${dev_EXEC} jq --version)
