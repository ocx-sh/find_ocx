---
title: Exec form and target form
description: How the exec prefix and imported targets differ in cost, environment and install time, and when a target is a shim.
---
<!-- doc_type: explanation -->

This page explains the two ways a build can run a tool from ocx, and why each has the limits it has.
The choice changes what is installed at configure, what environment the tool sees, and what a build needs on a clean machine.

## The exec form {#exec-form}

Every call sets `<name>_EXEC`, a command prefix that starts ocx for each use.
A call costs about 15 to 25 ms on a warm store, and it depends on the load of the host.
The tool runs in the exact environment that ocx composes for the group or the package.
Several first uses at once are safe: eight parallel first uses against one store each exit 0 and download each package once.
Configure installs nothing, so a clean machine downloads at the first build step that runs the tool.

## The target form {#target-form}

`TARGETS` runs one `ocx env` at configure, which installs the packages unless your lazy choice defers them.
Each name that ocx reports as a binary or an entry point becomes the imported executable `<name>::<tool>`.
A target runs the file directly, so it costs nothing per call and it sees no composed environment.
A tool that needs that environment, for example a `PATH` entry of its own package, belongs in the exec form.
The imported target is global, and a second call that finds a different file for the same name is refused.

## When a target is a shim {#shim}

For a deferred package, or an entry-point package, the file is a shim that starts ocx.
One warning per configure says so, whichever name raises it first.
A shim needs two things at build time: an absolute `OCX_BINARY_PIN` or an ocx on `PATH`, and the same `OCX_HOME` as the configure.
The exec form needs neither, because the prefix carries the pin itself.

A shim starts ocx with the raw environment of the build, so `ocx_policy()` does not govern it.
An ambient `OCX_NO_VERIFY` or `OCX_ALLOW_YANKED` reaches it, and the build-tool defaults do not.

## The toolchain directory {#toolchain-dir}

For a project, `TARGETS` makes ocx write `<project>/.ocx/toolchain/`, as it does for any project user.
`OCX_TOOLCHAIN_DIR` moves it, for example for a read-only source tree.
The directory ignores itself, so your `.gitignore` needs no line for it.

## Choose {#choose}

- Run in a build step, and want an exact environment: the exec form.
- Need the file for a command that takes a target, or want zero per-call cost: `TARGETS`.
- Need content for `find_package`, or for another platform: `ROOT`, which is not a way to run anything.

## Next steps {#next}

- [Run tools in a build step or as targets](../guides/run-tools.md) for the calls themselves.
- [When packages install](lazy-vs-eager.md) for the install times of each form.
- [Environment and arguments](env-and-config.md) for what a prefix carries.
