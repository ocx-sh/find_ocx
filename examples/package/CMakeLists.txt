# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Example: one package with no project file. The identifier carries the digest
# of the image index, so every platform is pinned (`ocx package inspect
# ocx.sh/jqlang/jq:1.8.2` prints it). The exec form needs nothing at configure;
# ROOT installs the package then and sets jq_ROOT.
# ocx.cmake and Findocx.cmake sit in cmake/, which `task test:examples` fills.
#
#   cmake -S . -B build && cmake --build build && ctest --test-dir build

cmake_minimum_required(VERSION 3.25...4.4)
project(ocx_example_package LANGUAGES NONE)

enable_testing()

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ocx)

ocx_bootstrap()

# region package
ocx_package(
  jq
  PACKAGES
    ocx.sh/jqlang/jq:1.8.2@sha256:c295300441831e002c0ba54df8e6126cdd4064c63be2464bdc6b68d0012beec6
  ROOT
)
message(STATUS "example: jq content at ${jq_ROOT}")
# endregion package

# region find-program
# find_program() ignores jq_ROOT (only find_package() reads it), so hand the root over as HINTS.
# NO_DEFAULT_PATH keeps a host jq from answering; NO_CACHE searches again when jq_ROOT moves.
find_program(JQ_EXECUTABLE NAMES jq HINTS "${jq_ROOT}" "${jq_ROOT}/bin" NO_DEFAULT_PATH NO_CACHE)
if(NOT JQ_EXECUTABLE)
  message(FATAL_ERROR "example: no jq under ${jq_ROOT}")
endif()
message(STATUS "example: find_program found ${JQ_EXECUTABLE}")
# endregion find-program

# region exec
add_custom_target(
  pretty
  ALL
  COMMAND ${jq_EXEC} jq . "${CMAKE_CURRENT_SOURCE_DIR}/data.json"
  VERBATIM
)
add_test(
  NAME jq_run
  COMMAND ${jq_EXEC} jq -e ".target == \"cmake\"" "${CMAKE_CURRENT_SOURCE_DIR}/data.json"
)
add_test(
  NAME jq_found_by_find_program
  COMMAND ${JQ_EXECUTABLE} -e ".target == \"cmake\"" "${CMAKE_CURRENT_SOURCE_DIR}/data.json"
)
# endregion exec
