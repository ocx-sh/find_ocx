---
title: Use a compiler from a package
description: Name a compiler that an ocx package provides, in the include file of a preset, and know the limits of each way to name it.
---
<!-- doc_type: how-to -->
<!-- doc_tier: integration -->

You want CMake to build with a compiler that comes from an ocx package, such as zig, and leave `CMakeLists.txt` as it is.
This page names the compiler in the include file after `ocx_toolchain`, which needs no `--fresh` between runs.
It lists the ways that do not work, each with its cause.

You need the include file and the preset of [Provide tools and packages before project()](toolchain-include.md), with the compiler in the toolchain group.
Ninja must be on `PATH`, as the limits below explain.

## Name the compiler in the include file {#recipe}

`ocx_toolchain` puts the `PATH` rows on `CMAKE_PROGRAM_PATH`.
`find_program` searches that variable, so it finds the compiler of the package.
The recipe sets `CMAKE_C_COMPILER` to the result.
Zig needs the argument `cc`, so the recipe also sets `CMAKE_C_COMPILER_ARG1`.

<!-- snippet: examples/toolchain_compiler/cmake/ocx_compiler.cmake#compiler -->

Naming the compiler here, and not with `-D` in the preset, keeps a second `cmake --preset` valid with no `--fresh`.
The preset passes no compiler for CMake to compare with its cache.
The example project configures twice, then builds and runs a C program.

<!-- snippet: examples/toolchain_compiler/CMakePresets.json -->

## Know the limits {#limits}

Each limit has a cause that you can check.

- The generator's build program is looked up before the include file runs. Put `ninja` on `PATH` or pass it as `CMAKE_MAKE_PROGRAM`.
- CMake caches the path of the compiler, so a changed group needs a fresh build tree: pass `--fresh`.
- A compiler named with `-DCMAKE_C_COMPILER=zig` in a preset needs `--fresh` on every later `cmake --preset`. CMake rewrites the cached compiler to its resolved path. The preset passes the bare name again, so CMake discards the cache before the include file has run.
- `CC` in the `environment` of a preset does not use `CMAKE_PROGRAM_PATH`. CMake looks `CC` up on the process `PATH` only.
- Do not list `CMAKE_PROJECT_TOP_LEVEL_INCLUDES` in `CMAKE_TRY_COMPILE_PLATFORM_VARIABLES`. The include file would run in every `try_compile` project, and the command refuses there.
- A lazy choice refuses. The `PATH` rows then hold shims and a deferred package has no prefix yet, so pass `LAZY_MODE never` or set the package's own mode.
- A tool that needs the composed environment of ocx at build time must be an entry point, or the build runs it through `<name>_EXEC` of `ocx_project`.

## Next steps {#next-steps}

- [Provide tools and packages before project()](toolchain-include.md) for the include file and preset.
- [Configure errors](../troubleshooting/configure-errors.md#include-file) for the refusals named above.
- [Exec form and target form](../concepts/exec-form-and-targets.md) for entry points and shims.
