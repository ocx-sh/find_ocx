# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Repo-internal test helpers - never part of the published module files.

# Wall-clock bound for every test; a ctest --timeout on the CI line covers
# anything registered outside these helpers.
if(NOT DEFINED OCX_TEST_TIMEOUT)
  set(OCX_TEST_TIMEOUT 600)
endif()

# Probes the leg's cmake for its full version and sets <out_var> to a
# test-name leaf like "cmake-3.31.12". Test names are slash-hierarchical
# (<test>/cmake-<version>) so IDE test explorers render one leaf per leg.
function(ocx_cmake_test_label out_var cmake_bin)
  execute_process(
    COMMAND "${cmake_bin}" --version
    RESULT_VARIABLE rc
    OUTPUT_VARIABLE out
    ERROR_VARIABLE err
    TIMEOUT 60
  )
  if(NOT "${rc}" STREQUAL "0" OR NOT out MATCHES "cmake version ([0-9][^ \n]*)")
    message(FATAL_ERROR "helpers: cannot probe the version of ${cmake_bin}:\n${out}${err}")
  endif()
  set(${out_var} "cmake-${CMAKE_MATCH_1}" PARENT_SCOPE)
  set(${out_var}_MAJOR_MINOR "${CMAKE_MATCH_1}" PARENT_SCOPE)
endfunction()

# Properties shared by every test. Every test here runs a `cmake -P` script,
# where the configure gate does nothing on 4.3 and older, so a warning in the
# output fails the test as the substitute.
function(__ocx_test_props name)
  set_tests_properties(
    ${name}
    PROPERTIES
      TIMEOUT ${OCX_TEST_TIMEOUT}
      FAIL_REGULAR_EXPRESSION "CMake Warning;CMake Deprecation Warning"
  )
endfunction()

# Registers the two tests of one CMake leg (OCX_TEST_CMAKE_<v>):
#   version_contract/<label>           the canary's `version` document has a `contract`
#                                      object (errors, commands, reports) at error contract 2 or above; the previous release reports error contract 1
#   version_contract_swapped/<label>   the same script with the two binaries swapped must fail,
#                                      on exit status and message together (tests/expect_failure.cmake)
function(ocx_add_contract_tests v)
  set(cmake_bin "${OCX_TEST_CMAKE_${v}}")
  ocx_cmake_test_label(label "${cmake_bin}")
  # A binary in the wrong slot would pass every test under the wrong name.
  string(REPLACE "_" "." slot "${v}")
  if(NOT label_MAJOR_MINOR MATCHES "^${slot}(\\.|$)")
    message(
      FATAL_ERROR
      "helpers: OCX_TEST_CMAKE_${v} is cmake ${label_MAJOR_MINOR}, expected ${slot}.x"
    )
  endif()
  # The configure gate, spelled for the leg: -Werror=author is the gate from 4.4,
  # -Werror=dev below it.
  if(label_MAJOR_MINOR VERSION_GREATER_EQUAL 4.4)
    set(gate -Werror=author)
  else()
    set(gate -Werror=dev)
  endif()
  set(script "${CMAKE_SOURCE_DIR}/tests/version_contract.cmake")

  set(name version_contract/${label})
  add_test(
    NAME ${name}
    COMMAND
      "${cmake_bin}" ${gate} "-DOCX_TEST_CANARY=${OCX_TEST_OCX_CANARY}"
      "-DOCX_TEST_PREVIOUS=${OCX_TEST_OCX_PREVIOUS}" -P "${script}"
  )
  __ocx_test_props(${name})

  set(name version_contract_swapped/${label})
  add_test(
    NAME ${name}
    COMMAND
      "${cmake_bin}"
      "-DEXPECT_ARGS=${gate};-DOCX_TEST_CANARY=${OCX_TEST_OCX_PREVIOUS};-DOCX_TEST_PREVIOUS=${OCX_TEST_OCX_CANARY};-P;${script}"
      "-DEXPECT_REGEX=reports error contract 2, expected below 2" -P
      "${CMAKE_SOURCE_DIR}/tests/expect_failure.cmake"
  )
  __ocx_test_props(${name})
endfunction()

# Kept only because site/pages/troubleshooting/configure-errors.md embeds this
# region (the 0.6 harness's nested opt-out). Delete both with the docs package.
# region nested-opt-out
# set(common_options "-DCMAKE_MODULE_PATH=${CMAKE_SOURCE_DIR}" "-DOCX_FROZEN=" "-DOCX_INDEX=")
# endregion nested-opt-out
