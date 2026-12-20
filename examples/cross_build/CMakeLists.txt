# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Example: a cross build for linux/arm64 finds a file of the target
# platform in the root of a package. The toolchain file calls ocx_package,
# which needs no project file. The file is a program that cannot run on the
# host, so the example reads its header instead of running it.
# ocx.cmake and Findocx.cmake sit in cmake/, which `task test:examples` fills.
#
#   cmake -S . -B build -DCMAKE_TOOLCHAIN_FILE=toolchain.cmake

cmake_minimum_required(VERSION 3.25...4.4)
project(ocx_example_cross_build LANGUAGES NONE)

enable_testing()

# region find
# Found under target_ROOT, which the toolchain file added to CMAKE_FIND_ROOT_PATH.
# The package keeps its program in the root itself, so the search names the root.
find_file(TARGET_FZF NAMES fzf PATHS ${target_ROOT} NO_DEFAULT_PATH REQUIRED)
# endregion find
message(STATUS "example: target program at ${TARGET_FZF}")

# The file is an ELF executable (7f454c46) for AArch64 (machine 0xb7 at byte 18).
file(READ "${TARGET_FZF}" header HEX LIMIT 20)
if(NOT header MATCHES "^7f454c46.*b700$")
  message(FATAL_ERROR "example: ${TARGET_FZF} is not an AArch64 ELF file: ${header}")
endif()
add_test(NAME target_program_is_arm64 COMMAND ${CMAKE_COMMAND} -E sha256sum "${TARGET_FZF}")
