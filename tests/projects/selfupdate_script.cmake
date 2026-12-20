# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# Script of the module update cases: includes the module (-DOCX_CMAKE), calls ocx_module_update(CALL_ARGS) when CALL is set.

include("${OCX_CMAKE}")
if(CALL)
  ocx_module_update(${CALL_ARGS})
endif()
if(OLD_COMMAND)
  ocx_self_update()
endif()
message(STATUS "SCRIPT done")
