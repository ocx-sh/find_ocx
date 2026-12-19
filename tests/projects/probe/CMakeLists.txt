# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Test project of tests/cases_*.py: includes the module under test (-DOCX_CMAKE) and
# prints what the cases assert on. MODE picks the scenario.

cmake_minimum_required(VERSION 3.25)
project(ocx_probe LANGUAGES NONE)
include("${OCX_CMAKE}")
if(NOT DEFINED MODE)
  set(MODE bootstrap)
endif()
if(MODE STREQUAL "bootstrap")
  ocx_bootstrap(${BOOT_ARGS})
  message(
    STATUS
    "RESULT exe=${ocx_EXECUTABLE} version=${ocx_VERSION} full=${ocx_VERSION_FULL} source=${ocx_SOURCE}"
  )
  if(TARGET ocx::ocx)
    get_target_property(loc ocx::ocx IMPORTED_LOCATION)
    get_target_property(glob ocx::ocx IMPORTED_GLOBAL)
    get_target_property(type ocx::ocx TYPE)
    message(STATUS "TARGET loc=${loc} global=${glob} type=${type}")
  endif()
  get_property(extra_ca GLOBAL PROPERTY __OCX_EXTRA_CA_CERTS)
  message(STATUS "EXTRA_CA ${extra_ca}")
  if(DEFINED ENV{OCX_QUIET})
    message(STATUS "QUIET defined=yes value=$ENV{OCX_QUIET}")
  else()
    message(STATUS "QUIET defined=no")
  endif()
  add_subdirectory(sub)
elseif(MODE STREQUAL "twice")
  # A second resolve in the same configure, against another manifest.
  ocx_bootstrap()
  set(OCX_INSTALL_DIST_URL "${SECOND_URL}")
  ocx_bootstrap(FORCE)
  message(STATUS "SECOND exe=${ocx_EXECUTABLE} full=${ocx_VERSION_FULL}")
elseif(MODE STREQUAL "emptyversion")
  ocx_bootstrap(VERSION ${NO_SUCH_VERSION})
elseif(MODE STREQUAL "emptytriple")
  ocx_bootstrap(TRIPLE ${NO_SUCH_TRIPLE})
elseif(MODE STREQUAL "emptyquoted")
  ocx_bootstrap(VERSION "")
elseif(MODE STREQUAL "lazy")
  __ocx_binary(exe)
  message(STATUS "LAZY exe=${exe}")
elseif(MODE STREQUAL "selfupdate")
  ocx_self_update()
else()
  message(STATUS "INCLUDED only")
endif()
