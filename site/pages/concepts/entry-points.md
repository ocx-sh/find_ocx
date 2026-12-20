---
title: Three entry points
description: The three ways to start find_ocx, the commands after include(ocx), find_package(ocx) and a top-level include file, and what each sets.
---
<!-- doc_type: explanation -->

This page explains the three entry points of find_ocx and when each one fits.
The choice decides who owns the call: your `CMakeLists.txt`, a find module, or a preset.

## The commands after include(ocx) {#commands}

`include(ocx)` defines the commands and sends no request.
`ocx_bootstrap`, `ocx_project`, `ocx_package`, `ocx_policy` and `ocx_get_exec` then work in any `CMakeLists.txt` that you own.
Use this entry point when the project runs tools or finds packages and you can edit it.
The commands resolve the ocx binary on first use, by the [order of the discovery](../guides/get-ocx.md#order).

## find_package(ocx) {#find-package}

`find_package(ocx)` runs the same discovery through `Findocx.cmake`, which sits beside `ocx.cmake`.
Use it when your own CMake code runs ocx, for example in a custom command.
It sets `ocx_FOUND`, `ocx_EXECUTABLE`, `ocx_VERSION`, `ocx_VERSION_FULL` and `ocx_SOURCE`, and defines the imported target `ocx::ocx`.
With nothing found and no permission to download, the package is not found: `REQUIRED` fails and a plain call does not.
`OCX_BOOTSTRAP=ON` permits the download here as well, and a rejected explicit source is an error in every case.

## The top-level include file {#include-file}

A file that `CMAKE_PROJECT_TOP_LEVEL_INCLUDES` lists runs inside the first `project()` call.
`ocx_toolchain` and `ocx_dependency_provider` work only there, so an unedited `CMakeLists.txt` finds ocx tools and packages.
No `ocx_bootstrap()` has run at that point, so ocx comes from discovery or `OCX_BOOTSTRAP=ON`.
The module never sets the variable, because the choice of the file belongs to you.

## Which one fits {#which}

- Own the `CMakeLists.txt` and run tools: the commands.
- Need the CLI itself in a custom command: `find_package(ocx)`.
- Cannot or will not edit `CMakeLists.txt`: the include file.

The three combine.
An include file can call `ocx_toolchain`, and the project can still call `ocx_project`.

## Under cmake -P {#script-mode}

A script has no project, so no target can exist.
`ocx_bootstrap`, `ocx_project` without `TARGETS` and `ocx_package` without `TARGETS` and `ROOT` work, and their prefixes run tools.
`TARGETS` and `ROOT` are refused, and so are the include-file commands.
`ocx_module_update` is the one command that runs only here.

## Next steps {#next}

- [Tell the module which ocx to use](../guides/get-ocx.md) for the discovery order.
- [Provide tools and packages before project()](../guides/toolchain-include.md) for the include file.
- [How find_ocx works](how-it-works.md) for what each call runs.
