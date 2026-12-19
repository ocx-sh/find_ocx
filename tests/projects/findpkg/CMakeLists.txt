# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Test project of tests/cases_findocx.py: find_package(ocx) from the top directory and from a
# subdirectory, the way a consumer calls it. FIND_ARGS is the argument list, OCX_MODULE_DIR the
# directory that holds Findocx.cmake and ocx.cmake. SEED_STALE=ON sets the result variables before
# the find, to show that a find which does not succeed clears them.

cmake_minimum_required(VERSION 3.25)
project(ocx_findpkg LANGUAGES NONE)

list(PREPEND CMAKE_MODULE_PATH "${OCX_MODULE_DIR}")
if(NOT DEFINED FIND_ARGS)
  set(FIND_ARGS 0.7 REQUIRED)
endif()
if(SEED_STALE)
  # a result left by an earlier find must not survive a find that does not succeed
  set(ocx_EXECUTABLE /stale/ocx)
  set(ocx_VERSION 9.9.9)
  set(ocx_VERSION_FULL 9.9.9)
  set(ocx_SOURCE stale)
endif()
find_package(ocx ${FIND_ARGS})
if(TARGET ocx::ocx)
  get_target_property(location ocx::ocx IMPORTED_LOCATION)
  get_target_property(global ocx::ocx IMPORTED_GLOBAL)
else()
  set(location "")
  set(global "")
endif()
message(
  STATUS
  "TOP found=${ocx_FOUND} exe=${ocx_EXECUTABLE} version=${ocx_VERSION} full=${ocx_VERSION_FULL} source=${ocx_SOURCE} target=${location} global=${global}"
)
add_subdirectory(sub)
