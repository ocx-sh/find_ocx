# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

# cmake -P: prints the contract table and the floor exactly as the module holds them, one
# `CONTRACT <path>=<number>` line each, so that a test compares the module's table with the
# bound binary's `version` output instead of a copy of the table.

include("${OCX_CMAKE}")
get_property(floor GLOBAL PROPERTY __OCX_CONTRACT_FLOOR)
get_property(table GLOBAL PROPERTY __OCX_CONTRACT)
message(STATUS "FLOOR ${floor}")
foreach(entry IN LISTS table)
  message(STATUS "CONTRACT ${entry}")
endforeach()
