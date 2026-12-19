# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Registers each site/casts/*.sh with the header "# cast: true" as the ctest doc/<key> (<key> is its
# "# doc:" line). The script is the test: it runs through the recorder's wrapper against the real module
# and the ocx canary, so a failing command in a cast fails the test. A script with "# cast: at-release" waits
# for the 0.7.0 release (it needs the module's default download) and is neither tested nor recorded.
# Not on Windows: the scripts are bash. Needs the variables of the root CMakeLists.txt.
if(CMAKE_HOST_WIN32)
  return()
endif()

file(GLOB cast_scripts CONFIGURE_DEPENDS "${CMAKE_CURRENT_LIST_DIR}/../site/casts/*.sh")
foreach(script IN LISTS cast_scripts)
  file(STRINGS "${script}" cast_line LIMIT_COUNT 1 REGEX "^# cast: ")
  if(cast_line STREQUAL "# cast: at-release")
    continue()
  elseif(NOT cast_line STREQUAL "# cast: true")
    message(
      FATAL_ERROR
      "casts: ${script} needs '# cast: true' or '# cast: at-release', found '${cast_line}'"
    )
  endif()
  file(STRINGS "${script}" doc_line LIMIT_COUNT 1 REGEX "^# doc: ")
  if(NOT doc_line MATCHES "^# doc: (.+)$")
    message(FATAL_ERROR "casts: ${script} has no '# doc: <key>' header")
  endif()
  set(doc "${CMAKE_MATCH_1}")
  file(STRINGS "${script}" only_line LIMIT_COUNT 1 REGEX "^# only: ")
  add_test(
    NAME "doc/${doc}"
    COMMAND "${CMAKE_CURRENT_LIST_DIR}/../site/scripts/run-cast-script.sh" "${script}"
  )
  # The wrapper takes cmake and ninja from PATH and the module's ocx from CAST_OCX: the canary, cmake 4.4.
  get_filename_component(cmake_dir "${OCX_TEST_CMAKE_4_4}" DIRECTORY)
  get_filename_component(ninja_dir "${OCX_TEST_NINJA}" DIRECTORY)
  set_tests_properties(
    "doc/${doc}"
    PROPERTIES
      LABELS docs
      TIMEOUT ${OCX_TEST_COLD_TIMEOUT}
      ENVIRONMENT "CAST_OCX=${OCX_TEST_OCX_CANARY}"
      ENVIRONMENT_MODIFICATIONS "PATH=path_list_prepend:${cmake_dir}:${ninja_dir}"
  )
  # "# only: Linux": ocx 0.7 canary fails to extract the foreign-platform package on macOS (archive_entry_escape). Shows as Not Run.
  if(only_line MATCHES "^# only: (.+)$" AND NOT CMAKE_HOST_SYSTEM_NAME STREQUAL CMAKE_MATCH_1)
    set_tests_properties("doc/${doc}" PROPERTIES DISABLED TRUE)
  endif()
endforeach()
