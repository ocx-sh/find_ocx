# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

cmake_minimum_required(VERSION 3.25...4.4)
project(cross_build LANGUAGES NONE)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ocx)

# The cast script edits this call with sed: it stays on one line.
# gersemi: off
ocx_project(NAME WIN PLATFORM windows/amd64 BINS jq)
# gersemi: on
file(GLOB files RELATIVE "${OCX_WIN_PATHS}" "${OCX_WIN_PATHS}/*")
message(STATUS "windows/amd64 content: ${files}")
