# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# An ordinary C project. The preset "compiler" lists an include file that names
# zig from the ocx.toml as the C compiler. ninja must be on PATH: CMake looks up
# the generator's program before the include file runs.
#
#   cmake --preset compiler && cmake --build build/compiler && ctest --test-dir build/compiler

cmake_minimum_required(VERSION 3.25...4.4)
project(hello C)

enable_testing()

message(STATUS "example: C compiler ${CMAKE_C_COMPILER}")

add_executable(hello hello.c)
add_test(NAME hello COMMAND hello)
set_tests_properties(hello PROPERTIES PASS_REGULAR_EXPRESSION "hello from the ocx compiler")
