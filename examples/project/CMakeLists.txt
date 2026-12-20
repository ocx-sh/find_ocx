# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Example: the tools of an ocx project in the exec form. ocx.toml declares jq in
# the default group and shellcheck in the lint group; ocx.lock pins both.
# ocx comes from discovery (OCX_EXECUTABLE, a binary on PATH); add
# ocx_bootstrap() to let the project download it. ocx.cmake and Findocx.cmake
# sit in cmake/, which `task test:examples` fills.
#
#   cmake -S . -B build && cmake --build build && ctest --test-dir build
#   cmake --build build --target lint

cmake_minimum_required(VERSION 3.25...4.4)
project(ocx_example_project LANGUAGES NONE)

enable_testing()

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ocx)

# region groups
# GROUPS picks the groups ocx composes; without it ocx selects default.
# Configure installs nothing: the first build that runs a tool does.
ocx_project(dev)
add_custom_target(
  validate
  ALL
  COMMAND ${dev_EXEC} jq -n -e --arg config "$<CONFIG>" [[$config | length >= 0]]
  VERBATIM
)

# LAZY_MODE reaches ocx as --lazy-mode: with always, only the package that runs downloads.
ocx_project(lint GROUPS lint LAZY_MODE always)
add_custom_target(
  lint
  COMMAND ${lint_EXEC} shellcheck "${CMAKE_CURRENT_SOURCE_DIR}/hello.sh"
  VERBATIM
)
# endregion groups

# region combined
# One prefix for tools of two groups; TOOLS names must be bindings of the selected groups.
ocx_project(ci GROUPS default lint TOOLS jq shellcheck)
add_test(
  NAME data_valid
  COMMAND ${ci_EXEC} jq -e ".greeting == \"hello\"" "${CMAKE_CURRENT_SOURCE_DIR}/data.json"
)
add_test(NAME shellcheck_hello COMMAND ${ci_EXEC} shellcheck "${CMAKE_CURRENT_SOURCE_DIR}/hello.sh")
# endregion combined
