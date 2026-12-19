# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Repo-internal test helpers - never part of the published module files.

# Wall-clock bound for every test; a ctest --timeout on the CI line covers
# anything registered outside these helpers.
if(NOT DEFINED OCX_TEST_TIMEOUT)
  set(OCX_TEST_TIMEOUT 180)
endif()
# The warm package store is a first download of about 1 GB on a CI runner (a compiler and two Pythons); a case that builds with the warm
# store runs ocx and the compiler of a package; a cold case downloads two small packages itself.
set(OCX_TEST_WARM_TIMEOUT 1500)
set(OCX_TEST_PACKAGE_TIMEOUT 420)
set(OCX_TEST_COLD_TIMEOUT 600)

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

# Registers every case of tests/run.py once per CMake leg (OCX_TEST_CMAKE_<v>), as
# <case>/cmake-<version>; a case that does not depend on the CMake binary runs once, as <case>/once,
# on the first leg. The driver runs one case in its own directory, with its own cache, server and
# scrubbed environment, so ctest -j is safe. A case that cannot run on this OS is registered
# anyway: the driver exits 77 (ctest: skipped) and the reason is the test property
# OCX_SKIP_REASON, so a platform gap is listed, never a silent pass.
#   run.py prints <case>|<once or per-cmake>|<skip reason on this OS>|<needs: warm, cold, fake or none, joined with +>, one per line
# A case that needs the warm package store requires the CTest fixture ocx_warm_store, which the test
# warm_store/setup fills once per run inside the build tree; a case that downloads packages into a store
# of its own ("cold") gets the longer limit of a first download on a CI runner; a case that copies the stand-in for
# ocx ("fake") requires the fixture ocx_fake_ocx, which the test fake_ocx/setup fills.
function(ocx_add_python_cases versions)
  set(driver "${CMAKE_SOURCE_DIR}/tests/run.py")
  execute_process(
    COMMAND "${OCX_TEST_PYTHON}" -I "${driver}" list
    RESULT_VARIABLE rc
    OUTPUT_VARIABLE listing
    ERROR_VARIABLE err
    ENCODING UTF-8
    TIMEOUT 120
  )
  if(NOT "${rc}" STREQUAL "0")
    message(FATAL_ERROR "helpers: cannot list the cases of ${driver} (${rc}):\n${err}")
  endif()
  string(REPLACE "\r" "" listing "${listing}")
  string(REPLACE "\n" ";" lines "${listing}")
  list(GET versions 0 first)
  set(warm_store "${CMAKE_BINARY_DIR}/warm/ocx-home")
  add_test(
    NAME warm_store/setup
    COMMAND
      "${OCX_TEST_PYTHON}" -I "${driver}" warm --canary "${OCX_TEST_OCX_CANARY}" --store
      "${warm_store}" --workdir "${CMAKE_BINARY_DIR}/work"
  )
  __ocx_test_props(warm_store/setup)
  set_tests_properties(
    warm_store/setup
    PROPERTIES FIXTURES_SETUP ocx_warm_store TIMEOUT ${OCX_TEST_WARM_TIMEOUT}
  )
  # The stand-in for ocx (tests/ocxfake.c) is compiled once per run, with the zig of the warm store.
  set(fake_exe "${CMAKE_BINARY_DIR}/fake/ocxfake")
  if(CMAKE_HOST_WIN32)
    string(APPEND fake_exe ".exe")
  endif()
  add_test(
    NAME fake_ocx/setup
    COMMAND
      "${OCX_TEST_PYTHON}" -I "${driver}" fake --canary "${OCX_TEST_OCX_CANARY}" --store
      "${warm_store}" --workdir "${CMAKE_BINARY_DIR}/work" --out "${fake_exe}"
  )
  __ocx_test_props(fake_ocx/setup)
  set_tests_properties(
    fake_ocx/setup
    PROPERTIES
      FIXTURES_REQUIRED ocx_warm_store
      FIXTURES_SETUP ocx_fake_ocx
      TIMEOUT ${OCX_TEST_PACKAGE_TIMEOUT}
  )
  foreach(line IN LISTS lines)
    if("${line}" STREQUAL "")
      continue()
    endif()
    string(REPLACE "|" ";" fields "|${line}")
    list(GET fields 1 case_name)
    list(GET fields 2 scope)
    list(LENGTH fields field_count)
    set(skip_reason "")
    set(needs none)
    if(field_count GREATER 3)
      list(GET fields 3 skip_reason)
    endif()
    if(field_count GREATER 4)
      list(GET fields 4 needs)
    endif()
    if(scope STREQUAL "once")
      set(legs "${first}")
    else()
      set(legs "${versions}")
    endif()
    foreach(v IN LISTS legs)
      set(cmake_bin "${OCX_TEST_CMAKE_${v}}")
      ocx_cmake_test_label(label "${cmake_bin}")
      if(scope STREQUAL "once")
        set(leaf once)
      else()
        set(leaf "${label}")
      endif()
      set(name "${case_name}/${leaf}")
      add_test(
        NAME ${name}
        COMMAND
          "${OCX_TEST_PYTHON}" -I "${driver}" run "${case_name}" --cmake "${cmake_bin}"
          --cmake-version "${label_MAJOR_MINOR}" --canary "${OCX_TEST_OCX_CANARY}" --previous
          "${OCX_TEST_OCX_PREVIOUS}" --ninja "${OCX_TEST_NINJA}" --workdir
          "${CMAKE_BINARY_DIR}/work" --label "${label}" --warm "${warm_store}" --fake "${fake_exe}"
      )
      __ocx_test_props(${name})
      set_tests_properties(${name} PROPERTIES SKIP_RETURN_CODE 77)
      string(REPLACE "+" ";" needs_list "${needs}")
      set(fixtures "")
      if("warm" IN_LIST needs_list)
        list(APPEND fixtures ocx_warm_store)
      endif()
      if("fake" IN_LIST needs_list)
        list(APPEND fixtures ocx_fake_ocx)
      endif()
      if(fixtures)
        set_tests_properties(${name} PROPERTIES FIXTURES_REQUIRED "${fixtures}")
      endif()
      if("warm" IN_LIST needs_list)
        set_tests_properties(${name} PROPERTIES TIMEOUT ${OCX_TEST_PACKAGE_TIMEOUT})
      elseif("cold" IN_LIST needs_list)
        set_tests_properties(${name} PROPERTIES TIMEOUT ${OCX_TEST_COLD_TIMEOUT})
      endif()
      if(NOT "${skip_reason}" STREQUAL "")
        set_tests_properties(
          ${name}
          PROPERTIES OCX_SKIP_REASON "${skip_reason}" LABELS skipped-on-this-os
        )
      endif()
    endforeach()
  endforeach()
endfunction()

# Kept only because site/pages/troubleshooting/configure-errors.md embeds this
# region (the 0.6 harness's nested opt-out). Delete both with the docs package.
# region nested-opt-out
# set(common_options "-DCMAKE_MODULE_PATH=${CMAKE_SOURCE_DIR}" "-DOCX_FROZEN=" "-DOCX_INDEX=")
# endregion nested-opt-out
