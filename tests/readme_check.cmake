# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# doc: readme/quick-start
# title: README quick start
# expect_exit: 0
#
# Script mode (cmake -P): the README quick start cannot use the site's snippet
# directive, because GitHub renders the README as is. This check keeps its two
# fences equal to the regions of examples/tutorial that the site pages and the
# tutorial recording use, then configures the README project itself in a scratch
# directory against the ocx canary, so the README never shows code that no test runs.
#   cmake -DROOT=<repository> -DOCX_TEST_OCX_CANARY=<ocx> -DWORK=<scratch dir> -P tests/readme_check.cmake

foreach(var ROOT OCX_TEST_OCX_CANARY WORK)
  if(NOT DEFINED ${var})
    message(FATAL_ERROR "readme_check: -D${var}=... is required")
  endif()
endforeach()

# Lines between "# region <name>" and "# endregion", the markers stripped.
function(region_of file name out_var)
  file(STRINGS "${file}" lines ENCODING UTF-8)
  set(inside FALSE)
  set(body "")
  foreach(line IN LISTS lines)
    if(line STREQUAL "# region ${name}")
      set(inside TRUE)
    elseif(line STREQUAL "# endregion")
      set(inside FALSE)
    elseif(inside)
      string(APPEND body "${line}\n")
    endif()
  endforeach()
  if(body STREQUAL "")
    message(FATAL_ERROR "readme_check: no region '${name}' in ${file}")
  endif()
  set(${out_var} "${body}" PARENT_SCOPE)
endfunction()

file(READ "${ROOT}/README.md" readme ENCODING UTF-8)
region_of("${ROOT}/examples/tutorial/ocx.toml" tools toml_body)
region_of("${ROOT}/examples/tutorial/CMakeLists.txt" full cmake_body)

function(expect_fence lang body)
  string(FIND "${readme}" "```${lang}\n${body}```" at)
  if(at EQUAL -1)
    message(
      FATAL_ERROR
      "readme_check: the README ${lang} fence differs from examples/tutorial:\n${body}"
    )
  endif()
endfunction()

expect_fence(toml "${toml_body}")
expect_fence(cmake "${cmake_body}")

# Configure what the README shows: the two fences, the committed lock of the tutorial and the two module
# files, with a scratch OCX_HOME so the developer's store gains nothing.
function(readme_fence lang out_var)
  string(REGEX MATCH "```${lang}\n([^`]*)```" _ "${readme}")
  set(${out_var} "${CMAKE_MATCH_1}" PARENT_SCOPE)
endfunction()

readme_fence(toml readme_toml)
readme_fence(cmake readme_cmake)
set(proj "${WORK}/proj")
file(REMOVE_RECURSE "${WORK}")
file(MAKE_DIRECTORY "${proj}/cmake" "${WORK}/home")
file(WRITE "${proj}/ocx.toml" "${readme_toml}")
file(WRITE "${proj}/CMakeLists.txt" "${readme_cmake}")
file(COPY "${ROOT}/examples/tutorial/ocx.lock" DESTINATION "${proj}")
file(COPY "${ROOT}/ocx.cmake" "${ROOT}/Findocx.cmake" DESTINATION "${proj}/cmake")
execute_process(
  COMMAND
    "${CMAKE_COMMAND}" -E env --unset=OCX_BOOTSTRAP --unset=OCX_ARGS --unset=OCX_BINARY_PIN
    --unset=OCX_NO_VERIFY --unset=OCX_ALLOW_YANKED --unset=OCX_INSTALL_VERSION
    --unset=OCX_INSTALL_DIST_URL --unset=OCX_INSTALL_MIRROR_URL --unset=OCX_INSTALL_BINARY
    "OCX_EXECUTABLE=${OCX_TEST_OCX_CANARY}" "OCX_HOME=${WORK}/home/ocx" "HOME=${WORK}/home"
    "USERPROFILE=${WORK}/home" "${CMAKE_COMMAND}" -S "${proj}" -B "${proj}/build"
  RESULT_VARIABLE rc
  OUTPUT_VARIABLE out
  ERROR_VARIABLE err
)
if(NOT rc EQUAL 0)
  message(
    FATAL_ERROR
    "readme_check: configuring the README project failed (${rc}):\n${out}\n${err}"
  )
endif()
message(STATUS "readme_check: the README project configures")
