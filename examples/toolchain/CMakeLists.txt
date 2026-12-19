# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# An ordinary project: it names no ocx command and finds jq and Python3 the
# way any project does. The presets in CMakePresets.json list an include file
# in CMAKE_PROJECT_TOP_LEVEL_INCLUDES, and that file makes ocx's tools win.
#
#   cmake --preset default && cmake --build build/default && ctest --test-dir build/default

cmake_minimum_required(VERSION 3.25...4.4)
project(ocx_example_toolchain LANGUAGES NONE)

enable_testing()

find_program(JQ_EXECUTABLE NAMES jq REQUIRED)
message(STATUS "example: jq at ${JQ_EXECUTABLE}")

find_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)
message(STATUS "example: Python3 at ${Python3_EXECUTABLE}")

# An in-house package: found only where something serves it.
find_package(Greeting QUIET)
if(Greeting_FOUND)
  message(STATUS "example: Greeting served by the project provider")
endif()

add_test(NAME jq_version COMMAND ${JQ_EXECUTABLE} --version)
add_test(NAME python_version COMMAND Python3::Interpreter --version)
