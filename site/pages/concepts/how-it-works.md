---
title: How find_ocx works
description: Why the module holds no OCX logic, the four things it resolves itself, and what runs at configure time and at build time.
---
<!-- doc_type: explanation -->

This page explains what find_ocx runs at configure and at build time, and why every package step stays inside the `ocx` binary.

## Why it never re-implements ocx {#why-shell-out}

The OCI protocol, registry authentication, the lock and the package store all belong to ocx.
If the module copied them into CMake, every ocx change would need a matching CMake change.
So the module drives the `ocx` binary and reads a few fields of its JSON reports.
A missing capability becomes an issue against ocx, and never a workaround in this module.

## The four things the module resolves {#four-things}

The module does resolve four things itself, and nothing else.

- The ocx binary: discovery, the handshake and, only on request, the download.
- The host target of a download, such as `x86_64-unknown-linux-musl`.
- The argument list of each ocx call, assembled from your arguments and `OCX_ARGS`.
- A few report fields, such as the binding names and the rows of `PATH` and `CMAKE_PREFIX_PATH`.

The module computes no store path, maps no platform of a package and parses no package reference.
It joins two reports on a digest that ocx prints and trusts the result.

## What runs at configure time {#configure}

`include(ocx)` defines commands and has no side effect.
The first command that needs ocx resolves the binary, once per configure.
A project call then runs one `ocx status` per project file and checks the lock, the groups and the tools.
It installs nothing.

A call with `TARGETS` or `ROOT`, and the commands before `project()`, also run `ocx env` or `ocx package env`.
That call installs the packages at configure, unless your lazy choice defers them.
`ocx.toml` and `ocx.lock` are watched, so editing either reruns the configure.

## What runs at build time {#build}

Every call sets a command prefix, `<name>_EXEC`, that re-enters `ocx exec` or `ocx package exec`.
Each build step that uses the prefix starts ocx, which installs a missing package on first use.
No wrapper script is written, so the prefix works in `add_custom_command`, `add_test` and `execute_process`.
[Exec form and target form](exec-form-and-targets.md) compares this with imported targets.

## Where state lives {#state}

The module keeps what it resolved in global properties and never in `CMakeLists.txt` state.
The cache holds only what you set with `-D`, and the entries that `ROOT` and the provider write, `<name>_ROOT` and `__OCX_ROOT_KEY_<name>`.
`ocx_get_exec` reads the prefix from the global property `OCX_EXEC_<name>`.
A property is per configure, so a new configure resolves everything again, and no memo carries over.

## Next steps {#next}

- [Three entry points](entry-points.md) explains the ways to start.
- [When packages install](lazy-vs-eager.md) explains when the network is touched.
- [What is verified](trust.md) explains the roots of trust.
