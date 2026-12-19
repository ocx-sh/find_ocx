# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Example toolchain file: the files of a package for the target platform, from
# a package that ships a library, handed to CMake's find_*() commands.
#
#   cmake -S . -B build -DCMAKE_TOOLCHAIN_FILE=toolchain.cmake

# region toolchain
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)

# CMake reads a toolchain file again for every compiler probe; ocx_package is safe to call twice.
# In your own project, vendor ocx.cmake into cmake/ and use that directory here.
list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_LIST_DIR}/cmake")
include(ocx)

# PLATFORM selects the build for the target, not the host. ROOT installs it and sets target_ROOT.
ocx_package(
  target
  PACKAGES ocx.sh/astral-sh/python-build-standalone:slim-3.14.9
  PLATFORM linux/arm64+libc.musl
  ROOT
)
list(APPEND CMAKE_FIND_ROOT_PATH "${target_ROOT}")

# Search the target root only: with the default BOTH a find_library() or
# find_package() would fall back to a host copy that cannot link or run on
# the target. Programs are the opposite: they run on the host.
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
# endregion toolchain
