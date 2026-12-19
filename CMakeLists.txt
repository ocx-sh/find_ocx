# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Repo-internal test harness (not part of the published module). It never
# includes the module under test to provision anything: `task test` resolves
# every binary and hands it over as a cache variable. Configure by hand with
# the same -D arguments, or not at all.
#
# Variable contract (every variable is required, an absolute path to an
# existing file; a missing one is a configure error that names `task test`):
#   OCX_TEST_OCX_CANARY     ocx binary the module is tested against (accepted, 0.7.0 canary)
#   OCX_TEST_OCX_PREVIOUS   newest 0.6.x ocx binary (refused)
#   OCX_TEST_CMAKE_3_25     cmake 3.25.2, the declared floor (PyPI wheel)
#   OCX_TEST_CMAKE_3_31     cmake 3.31 (ocx.sh/kitware/cmake)
#   OCX_TEST_CMAKE_4_4      cmake 4.4 (ocx.sh/kitware/cmake)
#   OCX_TEST_PYTHON         Python 3.11 or newer that runs tests/run.py (the case driver)
#   OCX_TEST_NINJA          ninja, the generator of every inner configure
# Every test calls a CMake binary by its explicit path, never ${CMAKE_COMMAND}.

cmake_minimum_required(VERSION 3.25...4.4)
project(find_ocx LANGUAGES NONE)

enable_testing()

set(OCX_TEST_VERSIONS 3_25 3_31 4_4)
set(_ocx_test_required OCX_TEST_OCX_CANARY OCX_TEST_OCX_PREVIOUS OCX_TEST_PYTHON OCX_TEST_NINJA)
foreach(v IN LISTS OCX_TEST_VERSIONS)
  list(APPEND _ocx_test_required OCX_TEST_CMAKE_${v})
endforeach()
foreach(var IN LISTS _ocx_test_required)
  if(NOT DEFINED ${var} OR NOT EXISTS "${${var}}" OR IS_DIRECTORY "${${var}}")
    message(
      FATAL_ERROR
      "find_ocx tests: ${var} is not set to an existing file (not a directory) ('${${var}}'). Run the suite with `task test`, which resolves every binary."
    )
  endif()
endforeach()

include(tests/helpers.cmake)

foreach(v IN LISTS OCX_TEST_VERSIONS)
  ocx_add_contract_tests(${v})
endforeach()
ocx_add_python_cases("${OCX_TEST_VERSIONS}")

# The cast scripts of the docs site, one test each, and the README quick start against examples/tutorial.
include(tests/casts.cmake)
add_test(
  NAME readme_check
  COMMAND
    "${OCX_TEST_CMAKE_4_4}" -DROOT=${CMAKE_CURRENT_SOURCE_DIR}
    -DOCX_TEST_OCX_CANARY=${OCX_TEST_OCX_CANARY} -DWORK=${CMAKE_CURRENT_BINARY_DIR}/readme_check -P
    ${CMAKE_CURRENT_SOURCE_DIR}/tests/readme_check.cmake
)
__ocx_test_props(readme_check)
set_tests_properties(readme_check PROPERTIES LABELS docs)
