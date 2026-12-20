---
title: find_ocx
description: Run pinned, sha256-verified command-line tools from a CMake build without installing them, using the OCX package manager.
---
<!-- doc_type: landing -->
<!-- doc_tier: first-steps -->

find_ocx runs pinned, sha256-verified tools such as `jq` or `shellcheck` from your CMake build without installing them, using the [OCX](https://ocx.sh) package manager.

<!-- snippet: examples/tutorial/CMakeLists.txt#full -->

## Why not install the tool first {#why}

A build that needs `jq` usually says "install jq first" in its README.
Or it calls `find_program` and takes whatever the host has.
Every machine then runs its own version.

FetchContent and CPM fetch sources to compile.
The vcpkg and Conan clients must be installed and configured before the build starts.
With find_ocx, a prebuilt tool runs at the digest your `ocx.lock` fixes, on every machine.
The module is two files that you copy into your repository.
It holds no package logic of its own and hands every package to the `ocx` binary.

## Four ways to start {#start}

This documentation is for CMake authors and the platform engineers who run their builds.

- [Run jq in a CMake build](tutorial.md): the shortest path to a first result
- [Tell the module which ocx to use](guides/get-ocx.md): find an installed ocx, or let the project download one
- [Run tools in a build step or as targets](guides/run-tools.md): the exec form and the target form
- [Move from 0.4 to 0.5](guides/migrate-0-5.md): every removed or renamed name and what replaces it

## Which entry point fits {#entry-points}

- Call `include(ocx)` and the commands in a `CMakeLists.txt` that you own. [Three entry points](concepts/entry-points.md) compares the options.
- Leave `CMakeLists.txt` unedited and [provide tools and packages before project()](guides/toolchain-include.md) from a preset.
- [Reproduce the build in CI](guides/ci.md) on Linux, macOS and Windows with the same lock.

## Look it up {#look-it-up}

- [Everyday guides](guides/index.md) and [fix a failing configure](troubleshooting/configure-errors.md)
- [What is verified](concepts/trust.md) and [when packages install](concepts/lazy-vs-eager.md)
- [Commands](reference/commands.md), [variables](reference/variables.md) and [Findocx.cmake](reference/findocx.md)
