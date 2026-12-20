# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# CMake allows one dependency provider, so a project with a provider of its own
# registers it after ocx's and hands every other name to ocx_provide_dependency.

# region chained
include(${CMAKE_CURRENT_LIST_DIR}/ocx_preamble.cmake)

macro(my_provider method name)
  if("${name}" STREQUAL "Greeting")
    set(Greeting_FOUND TRUE)
  else()
    ocx_provide_dependency(my_served "${method}" "${name}")
    if(my_served)
      find_package("${name}" ${ARGN} BYPASS_PROVIDER)
    endif()
    unset(my_served)
  endif()
endmacro()
cmake_language(SET_DEPENDENCY_PROVIDER my_provider SUPPORTED_METHODS FIND_PACKAGE)
# endregion chained
