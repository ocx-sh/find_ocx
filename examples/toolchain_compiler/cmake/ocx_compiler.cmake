# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# region compiler
include(${CMAKE_CURRENT_LIST_DIR}/ocx.cmake)
ocx_toolchain(GROUPS toolchain)

# ocx_toolchain put the PATH rows on CMAKE_PROGRAM_PATH, which find_program searches.
# Naming the compiler here, and not with -D in the preset, keeps a second `cmake --preset` valid with no --fresh.
find_program(ocx_zig NAMES zig NO_CACHE REQUIRED)
set(CMAKE_C_COMPILER "${ocx_zig}")
set(CMAKE_C_COMPILER_ARG1 cc)
# endregion compiler
