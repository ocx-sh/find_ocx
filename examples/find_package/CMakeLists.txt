# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Example: find ocx with find_package(). It takes an ocx from OCX_EXECUTABLE,
# the OCX_INSTALL_BINARY pair, OCX_BINARY_PIN, PATH or the module's cache, and
# downloads nothing unless the project asks (-DOCX_BOOTSTRAP=ON). A project
# that wants a pinned CLI everywhere calls ocx_bootstrap() instead.
# ocx.cmake and Findocx.cmake sit in cmake/, which `task test:examples` fills.
#
#   cmake -S . -B build && ctest --test-dir build

cmake_minimum_required(VERSION 3.25...4.4)
project(ocx_example_find_package LANGUAGES NONE)

enable_testing()

# region find-ocx
list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
# region find-package
find_package(ocx 0.7 REQUIRED)

message(STATUS "example: ocx ${ocx_VERSION} at ${ocx_EXECUTABLE} (${ocx_SOURCE})")
# endregion find-package

add_test(NAME ocx_version COMMAND ocx::ocx version)
# endregion find-ocx
