---
title: Make find_package see a package
description: Install a package at configure with ocx_package and ROOT, then find its content with find_package and find_program.
---
<!-- doc_type: how-to -->
<!-- doc_tier: everyday -->

A build needs the files of a package, such as a Python interpreter or a library, and not only a tool to run.
This page installs a package at configure with `ocx_package(... ROOT)` and points CMake's `find_package` and `find_program` at it.

You need a package identifier from the OCX registry.
Pin it with a digest when the build must not move, because `ocx_package` has no lock.

## Install the package and read its root {#root}

`ROOT` installs the package at configure and sets the cache entry `<name>_ROOT` to the prefixes of the package.
A later `find_package(<name>)` searches them, because CMake reads `<name>_ROOT` for the package of that name.
CMake reads `<name>_ROOT` only under policy CMP0074 NEW, which `cmake_minimum_required(VERSION 3.12)` or above sets, and ignores it below.

<!-- snippet: examples/package/CMakeLists.txt#package -->

The prefixes come from the `CMAKE_PREFIX_PATH` rows that ocx reports.
For each `PATH` row the prefix is its parent when the last segment is `bin`, and the row itself otherwise.
That heuristic serves CMake's own Find modules such as `Python3`.
The examples and cases of this repository use those modules.
None of them uses a package that ships a CMake config file.

<!-- doc-norun: a fragment of a project that includes ocx.cmake, the package is the one examples/toolchain locks -->

```cmake-norun
ocx_package(Python3 PACKAGES ocx.sh/astral-sh/python-build-standalone:slim-3.14.9 ROOT)
find_package(Python3 COMPONENTS Interpreter REQUIRED)
```

<!-- /doc-norun -->

The call finds the interpreter of the package, and `Python3_ROOT` holds the package's content directory.

## Find a program with HINTS {#find-program}

`find_program` ignores `<name>_ROOT`, and only `find_package` reads it.
Pass the root as `HINTS` instead.
The recording shows a search that misses the root, then one with `HINTS` that hits.

<!-- cast: guides-find-package/find-program -->

<!-- snippet: examples/package/CMakeLists.txt#find-program -->

`NO_DEFAULT_PATH` keeps a copy on the host from answering.
`NO_CACHE` makes `find_program` search again when `<name>_ROOT` moves.

## When the package or the root changes {#changes}

CMake keeps `<name>_DIR` in the cache as the record of which copy won.
The module drops `<name>_DIR` when the value of `<name>_ROOT` changes, so a new package does not keep the old answer.
An unchanged package keeps it.

## Foreign platforms and deferred packages {#platform-deferred}

`PLATFORM <platform>` selects the build of a package for another platform, and it needs `ROOT`.
Without `ROOT` the call is refused with `PLATFORM has no use without ROOT`.
[Cross-build with the content of another platform](cross-build.md) uses it.

A package that ocx defers has no content at configure, so `ROOT` is refused.
The message reads `the package is deferred, its PATH row <path> does not exist yet`.
Its fix is `pass LAZY_MODE never on this call, or set the package's own lazy mode to never`.
Pass `LAZY_MODE never` on the call, and ocx installs the package.

## Next steps {#next-steps}

- [Provide tools and packages before project()](toolchain-include.md) when the project must stay unedited and `find_package` should reach ocx from a preset.
- [Run tools in a build step or as targets](run-tools.md) to run the tools of the same package instead.
- [Configure errors](../troubleshooting/configure-errors.md#packages-and-targets) for the messages above.
