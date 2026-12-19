---
title: Provide tools and packages before project()
description: Make an unedited CMakeLists.txt find ocx tools and packages with a three-line include file and a preset, using ocx_toolchain and ocx_dependency_provider.
---
<!-- doc_type: how-to -->
<!-- doc_tier: integration -->

A project that you do not own, or do not want to edit, calls `find_program(jq)` and `find_package(Python3)`.
This page makes those calls find tools and packages from ocx, with a three-line include file that a preset lists.
No line of `CMakeLists.txt` changes.

You need a project file `ocx.toml` and its `ocx.lock`, with the tools in groups, and a way to run ocx at configure.
The module finds ocx through discovery or `OCX_BOOTSTRAP=ON`, because no `ocx_bootstrap()` has run at this point.

## Group the tools and the packages {#groups}

Put what the build runs in one group, and what `find_package` serves in another.
Here `toolchain` holds `jq`, and `deps` holds a binding named `Python3`.

<!-- snippet: examples/toolchain/ocx.toml -->

A binding name in a group that the provider serves is the name of a `find_package` call, with the case as written.

## Write the include file {#include-file}

The file includes the module and names the groups.
`ocx_toolchain` puts the tools of its groups where `find_program` finds them, and `ocx_dependency_provider` serves `find_package` from its groups.
The groups are required, because the module chooses none for you.

<!-- snippet: examples/toolchain/cmake/ocx_preamble.cmake#preamble -->

`ocx_toolchain` runs one `ocx env` for the groups and installs the packages unless your lazy choice defers them.
It prepends the `PATH` rows to `CMAKE_PROGRAM_PATH` and the prefixes to `CMAKE_PREFIX_PATH`, and it sets nothing else.
A prefix is the parent of a `PATH` row whose last segment is `bin`, and the row itself otherwise.
Nothing is written to the cache.
`FILE` and `LAZY_MODE` work as they do for `ocx_project`, and the default `FILE` is the `ocx.toml` of the top-level source directory.

## List the file in a preset {#preset}

The preset sets `CMAKE_PROJECT_TOP_LEVEL_INCLUDES`.
The module never sets that variable, because the choice of the file belongs to you.
Use preset schema version 6 or lower, so CMake 3.25 reads it.

<!-- snippet: examples/toolchain/CMakePresets.json -->

With the preset, an unedited `CMakeLists.txt` finds the ocx copy.
The recording configures the example and prints where `jq` and `Python3` came from.

<!-- cast: guides-toolchain-include/preset -->

## Know what the provider serves {#provider}

A `find_package(<X>)` whose name is a binding of the groups runs one `ocx env`, sets `<X>_ROOT` from the reported rows, and then calls the real `find_package` with `BYPASS_PROVIDER`.
A version, `REQUIRED`, `QUIET` and `COMPONENTS` reach CMake unchanged.
Any other name, and any method but `FIND_PACKAGE`, falls through to CMake untouched.
Leave a package out of the groups when you want to choose its prefix yourself.
The binding wins over a `-D<X>_ROOT` of the caller, and `<X>_DIR` is dropped from the cache when the value changes.

## Limits {#limits}

- Both commands run in the file that the first `project()` call includes, and refuse anywhere else. That covers `CMakeLists.txt`, a subdirectory, a second call and `cmake -P`.
- A stale or missing lock and an unknown group are refused before `project()` enables a language.
- Each command takes one call per configure, with every group in `GROUPS`.
- The install happens at configure, because both commands need the prefixes.
- `ocx.toml` and `ocx.lock` are watched, as for `ocx_project`.

[Configure errors](../troubleshooting/configure-errors.md#include-file) quotes each refusal.

## Next steps {#next-steps}

- [Use a compiler from a package](compiler-from-a-package.md) to name a compiler in the same include file.
- [Keep your own dependency provider](chain-a-provider.md) when the project registers a provider already.
- [Make find_package see a package](find-package.md) for the same prefixes without a preset.
