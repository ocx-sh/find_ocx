# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Example: a tool as an imported target. TARGETS installs the tools at
# configure and creates dev::jq, a global target that every directory sees.
# ocx.cmake and Findocx.cmake sit in cmake/, which `task test:examples` fills.
#
#   cmake -S . -B build && cmake --build build && ctest --test-dir build

cmake_minimum_required(VERSION 3.25...4.4)
project(ocx_example_targets LANGUAGES NONE)

enable_testing()

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ocx)

# region targets
# TOOLS filters the targets; it never filters the install.
ocx_project(dev TARGETS TOOLS jq)

add_custom_command(
  OUTPUT greeting.stamp
  COMMAND dev::jq -e ".greeting == \"hello\"" "${CMAKE_CURRENT_SOURCE_DIR}/data.json"
  COMMAND ${CMAKE_COMMAND} -E touch greeting.stamp
  DEPENDS data.json
  VERBATIM
)
add_custom_target(greeting ALL DEPENDS greeting.stamp)
# endregion targets

add_test(
  NAME data_valid
  COMMAND dev::jq -e ".target == \"cmake\"" "${CMAKE_CURRENT_SOURCE_DIR}/data.json"
)

# The imported target is global: a subdirectory uses it with no call of its own.
add_subdirectory(sub)
