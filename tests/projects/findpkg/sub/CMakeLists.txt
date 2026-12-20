# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# A second directory: Findocx.cmake runs again here and must set every result again.

find_package(ocx ${FIND_ARGS})
if(TARGET ocx::ocx)
  get_target_property(location ocx::ocx IMPORTED_LOCATION)
else()
  set(location "")
endif()
message(
  STATUS
  "SUB found=${ocx_FOUND} exe=${ocx_EXECUTABLE} version=${ocx_VERSION} full=${ocx_VERSION_FULL} source=${ocx_SOURCE} target=${location}"
)
