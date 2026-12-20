# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Script mode (cmake -P): the binary bound as the canary reports a `contract`
# object with `errors`, `commands` and `reports` at error contract 2 or above;
# the previous release (0.6.8) reports a contract too, but at error contract 1,
# which is what the module refuses.
#   -DOCX_TEST_CANARY=<ocx> -DOCX_TEST_PREVIOUS=<ocx>

foreach(var OCX_TEST_CANARY OCX_TEST_PREVIOUS)
  if(NOT DEFINED ${var})
    message(FATAL_ERROR "version_contract: -D${var}=<ocx binary> is required")
  endif()
endforeach()

# OCX_QUIET empties every success report.
unset(ENV{OCX_QUIET})

# Sets <out_var> to the JSON of `<ocx> --format json version`.
function(version_document out_var ocx)
  execute_process(
    COMMAND "${ocx}" --format json version
    RESULT_VARIABLE rc
    OUTPUT_VARIABLE out
    ERROR_VARIABLE err
    ENCODING UTF-8
    TIMEOUT 60
  )
  # A timeout leaves a text, not a number, in rc.
  if(NOT "${rc}" STREQUAL "0")
    message(FATAL_ERROR "version_contract: '${ocx} --format json version' failed (${rc}):\n${err}")
  endif()
  set(${out_var} "${out}" PARENT_SCOPE)
endfunction()

# Fails unless <ocx>'s `contract` object has errors, commands and reports and its
# `errors` number is at least (EXPECT_CURRENT) or below the canary's 2.
function(check_contract ocx expect_current)
  version_document(doc "${ocx}")
  string(JSON type ERROR_VARIABLE err TYPE "${doc}" contract)
  if(NOT "${err}" STREQUAL "NOTFOUND" OR NOT type STREQUAL OBJECT)
    message(FATAL_ERROR "version_contract: ${ocx} has no contract object (${err}):\n${doc}")
  endif()
  foreach(member errors commands reports)
    string(JSON member_type ERROR_VARIABLE merr TYPE "${doc}" contract ${member})
    if(NOT "${merr}" STREQUAL "NOTFOUND")
      message(FATAL_ERROR "version_contract: ${ocx} contract has no '${member}': ${merr}")
    endif()
  endforeach()
  string(JSON errors GET "${doc}" contract errors)
  if(expect_current AND errors LESS 2)
    message(
      FATAL_ERROR
      "version_contract: ${ocx} reports error contract ${errors}, expected 2 or above"
    )
  elseif(NOT expect_current AND NOT errors LESS 2)
    message(
      FATAL_ERROR
      "version_contract: ${ocx} reports error contract ${errors}, expected below 2"
    )
  endif()
endfunction()

check_contract("${OCX_TEST_PREVIOUS}" OFF)
check_contract("${OCX_TEST_CANARY}" ON)
