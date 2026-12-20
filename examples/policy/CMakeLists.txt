# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Example: ocx_policy() is the only way OCX_NO_VERIFY and OCX_ALLOW_YANKED reach
# ocx. An ambient value of either is dropped; the call applies to the commands
# that follow it. The prefix of each call shows the difference.
# ocx.cmake and Findocx.cmake sit in cmake/, which `task test:examples` fills.
#
#   cmake -S . -B build && cmake --build build && ctest --test-dir build

cmake_minimum_required(VERSION 3.25...4.4)
project(ocx_example_policy LANGUAGES NONE)

enable_testing()

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ocx)

# region policy
# Verified: no call yet, so the prefix carries no OCX_NO_VERIFY.
ocx_project(strict)

# From here on ocx skips signature verification, for every command and directory.
ocx_policy(ALLOW_UNVERIFIED)
ocx_project(relaxed)
# endregion policy

list(FIND relaxed_EXEC OCX_NO_VERIFY=1 relaxed_index)
list(FIND strict_EXEC OCX_NO_VERIFY=1 strict_index)
if(relaxed_index EQUAL -1)
  message(FATAL_ERROR "example: the relaxed prefix lacks OCX_NO_VERIFY=1: ${relaxed_EXEC}")
endif()
message(STATUS "example: relaxed prefix has OCX_NO_VERIFY=1")
if(NOT strict_index EQUAL -1)
  message(FATAL_ERROR "example: the strict prefix has OCX_NO_VERIFY=1: ${strict_EXEC}")
endif()
message(STATUS "example: strict prefix has none")

add_test(
  NAME strict_jq
  COMMAND ${strict_EXEC} jq -n -e true
)
add_test(
  NAME relaxed_jq
  COMMAND ${relaxed_EXEC} jq -n -e true
)
