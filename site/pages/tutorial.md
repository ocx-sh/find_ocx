---
title: Run jq in a CMake build without installing it
description: Add find_ocx to an empty CMake project and run a pinned jq from a build target, with nothing installed beyond CMake and the ocx CLI.
---
<!-- doc_type: tutorial -->
<!-- doc_tier: first-steps -->

In this tutorial you add find_ocx to an empty CMake project and run `jq` from a build target.
The build prints the `jq` version it ran.
You never install `jq`, and anyone who clones the project gets the same version.

You need CMake 3.25 or later and network access to the registry or a mirror.
You also need ocx 0.7.0 or later on `PATH` to write the lock once ([install it](https://ocx.sh/install/)).
A machine with no ocx can [get one first](guides/get-ocx.md).

## Vendor the two files {#vendor-the-module}

Download `Findocx.cmake` and `ocx.cmake` from the [release assets](https://github.com/ocx-sh/find_ocx/releases).
Put both in a `cmake/` directory of an empty project.

Run `ls cmake`.
It lists `Findocx.cmake` and `ocx.cmake`.
Copying these files into your repository is the whole installation.

## Pin the tool {#pin-the-tool}

Create `ocx.toml` in the project root, next to the `CMakeLists.txt` you write in the next step.
It names the tools your build runs.

<!-- snippet: examples/tutorial/ocx.toml#tools -->

The tag `latest` is a moving target.
The lock step below freezes it to an exact digest.

## Declare the project {#declare-the-project}

Create `CMakeLists.txt`.

<!-- snippet: examples/tutorial/CMakeLists.txt#full -->

The `include(ocx)` line defines commands and does nothing else.
The `ocx_bootstrap()` line finds the `ocx` on your `PATH` and downloads nothing.
The `ocx_project(dev)` call reads `ocx.toml` and `ocx.lock`, and it sets `dev_EXEC`.
That variable is a command prefix that runs a tool from the pinned toolchain.
The `show_jq` target uses it to run `jq --version` on every build.

## Lock, configure and build {#lock-configure-build}

Run three commands.
The first writes `ocx.lock`, and the second configures the project.
The third builds it, which runs `jq`.

<!-- snippet: site/casts/tutorial__first-configure.sh#cast -->

<!-- cast: tutorial/first-configure -->

The lock step prints a table with the digest of the `jq` build for your platform.
The build ends with a line like `jq-1.8.2`.
Your paths, digests and timings differ from the recording.

The configure step moved no package.
The `jq` ran through `ocx exec`, and it never reached your `PATH`.
The lock file fixes its version, so a rebuild on any machine prints the same line.

`ocx lock` also warns about merge conflicts in your lock file.
Add the line `ocx.lock merge=union` to a `.gitattributes` file, so branches that both change the lock merge cleanly.

## What you built {#what-you-built}

You have a CMake project that runs a tool nobody installed, at a version the lock file fixes.
Commit `ocx.toml`, `ocx.lock` and the `cmake/` directory.
A teammate or a CI runner then builds with nothing installed beyond CMake and an ocx.
Their configure still moves no package, and the first build that runs `jq` downloads it into their ocx store.

## Next steps {#next-steps}

- [Add or change a pinned tool](guides/add-a-tool.md) to run more tools and keep rarely used ones in groups.
- [Run tools in a build step or as targets](guides/run-tools.md) for `add_test`, `execute_process` and imported targets.
- [Read how find_ocx works](concepts/how-it-works.md) for what ran under the hood.
- [Fix a failing configure](troubleshooting/configure-errors.md) when a step above does not end as described.
