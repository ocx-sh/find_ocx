---
title: Build offline or frozen
description: Pass root flags such as --offline and --frozen to every ocx call through OCX_ARGS, so a warm store answers a configure and a build with no network.
---
<!-- doc_type: how-to -->
<!-- doc_tier: integration -->

A build must run with no network, or ocx must refuse to resolve anything the lock does not pin.
This page sets that up with `OCX_ARGS`, the list of root flags that the module puts on every ocx call.
The module forces no mode, so offline, frozen and lazy are your choice.

You need a project with a committed `ocx.lock` and a store that already holds its packages.
Without a warm store, an offline first use fails.

## Set OCX_ARGS {#set}

`OCX_ARGS` is a CMake list, for example `--offline;--frozen` or `--index;<dir>`.
A preset can set it, because a CMake variable wins over the environment variable of the same name.
The environment value is a CMake list too, so write `OCX_ARGS="--offline;--frozen"`.
A space makes one argument, and ocx refuses it.

<!-- snippet: examples/offline/CMakePresets.json -->

The `online` preset fills the store, and the `offline` preset inherits it and adds the flags.
The project file does not change.

## Warm the store, then go offline {#warm}

Configure and build once online, so ocx installs every tool the build runs.
Then configure and build again in a fresh build directory with the offline preset.
The recording does this with every network route dead.

<!-- cast: guides-offline-and-frozen/frozen-offline -->

The exec form moves no bytes at configure, so a cold store configures and then fails at the first build use with ocx's own error.
A `TARGETS` call installs at configure and is refused there with `ocx env exited ...`.
`ocx pull` before the build is the explicit way to warm a store, and it is yours to run, because the module never calls it.

## Know what the module does with the flags {#reads}

The module reads `OCX_ARGS` at configure and writes it into the generated build files.
A later change of the environment does not reach the build, so reconfigure after you change it.
It validates no flag, and ocx rejects a bad one.
A flag that silences the report, such as `--quiet`, is refused at the `status` call: `ocx printed no status report`.

## Choose lazy mode yourself {#lazy}

Lazy mode decides which packages ocx installs when a tool first runs.
Set it with `lazy-mode` in `ocx.toml`, with the environment variable `OCX_LAZY_MODE`, or with `LAZY_MODE` on one call.
The module sets none of them.
A warm store has to hold what the build runs, so choose the mode before you warm it.
[When packages install](../concepts/lazy-vs-eager.md) has the full picture.

## Next steps {#next-steps}

- [Reproduce the build in CI](ci.md) uses the same flags for an offline second configure.
- [Add or change a pinned tool](add-a-tool.md) to refresh a lock on purpose.
- [Environment and arguments](../concepts/env-and-config.md) for what else reaches ocx unchanged.
