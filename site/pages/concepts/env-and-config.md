---
title: Environment and arguments
description: What the module sets on every ocx call, what it passes on untouched, and how a CMake variable, an environment variable and an argument override each other.
---
<!-- doc_type: explanation -->

This page explains which environment an ocx call gets from the module and which part comes from your build.
It tells you where to set a value so that it reaches ocx, and where a value is dropped on purpose.

## What the module sets {#sets}

Every exec prefix of a call starts with `cmake -E env` and these entries.

- `OCX_BINARY_PIN=<ocx>`, so a nested ocx or a shim finds the binary that the module chose.
- `OCX_NO_PROJECT=1`, for `ocx_project` only, because `package exec` does not read a project.
- Four build-tool defaults: `OCX_NO_CONSENT=1`, `OCX_NO_UPDATE_CHECK=1`, `OCX_SELF_UPDATE=manual` and `OCX_NO_CONFIG_REFRESH=1`.
  They keep ocx from stamping shell consent for the project.
  They also stop its background checks for a new release and for moved tags, its self-update, and the background refresh of its managed configuration.
- `OCX_EXTRA_CA_CERTS=<bundle>`, when `OCX_INSTALL_CA_BUNDLE` was used.
- The policy entries of `ocx_policy`: `OCX_NO_VERIFY=1` and `OCX_ALLOW_YANKED=1` when allowed, and `--unset=` of the same names otherwise.

The configure-time reads of `version`, `status` and `env` also run with `OCX_QUIET=0`, because `OCX_QUIET=1` would empty their reports.

## What a default yields to {#defaults}

A CMake variable of the same name replaces a build-tool default, and an empty one drops the entry.
A default that the environment of the build already sets is left to the environment, and the module writes no entry for it.
So `OCX_SELF_UPDATE=notify` in your environment stays, and `-DOCX_SELF_UPDATE=manual` replaces it.

## What passes through untouched {#inherited}

Everything else comes from the environment of the build.
That covers credentials, proxies, `OCX_HOME`, registry mirrors, `OCX_LAZY_MODE` and `OCX_OFFLINE`.
The module sets none of `OCX_HOME`, `OCX_LAZY_MODE` or `OCX_OFFLINE`, so your choice of store, lazy mode and offline mode reaches ocx unchanged.
The module reads none of the variables of ocx's registry authentication or mirrors, and ocx reads what it supports.

## Where a value can come from {#precedence}

A CMake variable wins over the environment variable of the same name.
An empty value counts as unset, except where a variable's entry says otherwise.
A `-D` value stays in `CMakeCache.txt` until you pass `-U` or `--fresh`.
An environment value is read at configure, and `OCX_ARGS` is written into the generated build files, so reconfigure after a change.

## Arguments the module does not validate {#arguments}

`OCX_ARGS`, `EXEC_OPTIONS` and `LAZY_MODE` go to ocx as given, and ocx validates them.
A value that contains `;` is refused, because the prefix is a CMake list.
That check sees whole arguments, so it cannot see inside the elements of `OCX_ARGS`.
A list that expands to nothing, as in `GROUPS ${groups}` with `groups` unset, is the same as no `GROUPS`.
An empty string argument is refused, because it usually means that a variable is unset.

## Next steps {#next}

- [Build offline or frozen](../guides/offline-and-frozen.md) for `OCX_ARGS`.
- [Variables](../reference/variables.md) lists every variable the module reads.
- [Switch verification off on purpose](../guides/policy.md) for the policy entries.
