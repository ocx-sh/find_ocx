# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# cmake -P entry point of the module: resolves ocx and prints the results.

include("${OCX_CMAKE}")
ocx_bootstrap()
message(STATUS "RESULT exe=${ocx_EXECUTABLE} version=${ocx_VERSION} source=${ocx_SOURCE}")
if(TARGET ocx::ocx)
  message(STATUS "TARGET yes")
else()
  message(STATUS "TARGET no")
endif()
