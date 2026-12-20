---
title: Cross-build with the content of another platform
description: Install a package for a platform other than the host in a toolchain file, and let find_library and find_package search it.
---
<!-- doc_type: how-to -->
<!-- doc_tier: integration -->

You build on one CPU or operating system for another, for example `linux/arm64` from an x86-64 laptop.
The target needs its own libraries and headers, and a copy from another machine leaves two sets of versions to keep in sync.
This page installs the package for the target platform in a toolchain file and hands its root to CMake's `find_*` commands.

You need a package identifier whose package publishes a build for the target platform.
Foreign content is files to link or to ship, not tools to run, so it never runs on the host.

## Request the platform in the toolchain file {#toolchain-file}

Call `ocx_package` with `ROOT` and `PLATFORM`, and add the root to `CMAKE_FIND_ROOT_PATH`.
`PLATFORM` is passed to ocx as `-p <platform>`, and ocx matches it against the platforms the package publishes.
A package built per libc is named like `linux/arm64+libc.musl`, and the example passes that value.
The module passes the text on unchanged, and ocx decides whether a build of the package matches it.
`PLATFORM` needs `ROOT`, and without it the call is refused with `PLATFORM has no use without ROOT`.

<!-- snippet: examples/cross_build/toolchain.cmake#toolchain -->

`ROOT` installs the foreign build at configure and sets `target_ROOT` to its prefixes.
CMake reads a toolchain file again for each compiler probe, so the state it sets is global and the call must be safe to repeat.
A repeated `ocx_package` call with the same name and arguments is safe.

## Narrow the search to the target {#find-root-modes}

The four `CMAKE_FIND_ROOT_PATH_MODE_*` lines decide where `find_*` looks.
With `ONLY`, a library, header, file or package comes from the target root, and a host copy never answers.
Without them, the default `BOTH` falls back to a host copy that cannot link or run on the target.
Programs are the opposite: they run on the host, so they stay on `NEVER`.

## Find the target content {#find}

The example package ships one program for the target, so the project calls `find_file` and names the root, which the toolchain file set.
A package with libraries and headers is found by plain `find_library` and `find_path`, because the root is already on the search path.
The `find_file` call follows the `CMAKE_FIND_ROOT_PATH_MODE_INCLUDE` line.

<!-- snippet: examples/cross_build/CMakeLists.txt#find -->

The example checks that the file it found is an executable for AArch64, so a host copy cannot pass.
Configure it with the toolchain file:

<!-- doc-norun: shown as the example header comment gives it, examples/cross_build runs it in task test:examples -->

```bash-norun
cmake -S . -B build -DCMAKE_TOOLCHAIN_FILE=toolchain.cmake
```

<!-- /doc-norun -->

The recording configures a toolchain project and lists the program it found in the target root.

<!-- cast: guides-cross-build/target-root -->

## Next steps {#next-steps}

- [Make find_package see a package](find-package.md) for `ROOT` on the host platform.
- [Exec form and target form](../concepts/exec-form-and-targets.md) for why foreign content cannot run.
- [Configure errors](../troubleshooting/configure-errors.md#packages-and-targets) for the messages of `ROOT` and `PLATFORM`.
