---
title: When packages install
description: What ocx installs and when, under its default and under a lazy choice, which command triggers an install, and who chooses the mode.
---
<!-- doc_type: explanation -->

This page explains when a package reaches the ocx store, and who decides.
It matters for CI cost, for offline builds and for the first build on a clean machine.

## Two modes of ocx {#modes}

Under its default, ocx installs the whole selected group the first time a tool of that group runs.
Under a lazy choice, ocx installs only the package that runs, and the other packages stay deferred.
The module forces neither mode, because the choice belongs to the caller.

## Who chooses {#who}

Three places set the mode, and each gives ocx the same instruction.

1. `LAZY_MODE <mode>` on one call, which the module passes as `--lazy-mode <mode>`.
2. `OCX_LAZY_MODE` in the environment, which the module inherits and never sets.
3. `lazy-mode` in `ocx.toml`, or ocx's own default.

Without `LAZY_MODE`, the module passes nothing and ocx decides.
[Build offline or frozen](../guides/offline-and-frozen.md#lazy) shows where to set it.

## Which command installs when {#table}

| Form | At configure | At build |
|---|---|---|
| `ocx_project`, `ocx_package` (exec form) | Nothing installs. | The first use installs, the whole group or the one package. |
| `TARGETS` | Installs, unless a lazy choice defers it. | Nothing, the file exists. |
| `ROOT` | Installs, and a lazy choice is refused. | Nothing. |
| `ocx_toolchain`, `ocx_dependency_provider` | Installs, unless a lazy choice defers it. | Nothing. |

A deferred package leaves a shim or a missing prefix, and the commands that need a real prefix refuse with `pass LAZY_MODE never on this call, or set the package's own lazy mode to never`.

## No reconfigure memo {#no-memo}

The module keeps no resolution across configures.
Every configure asks ocx for the status of each project file again, and that call is cheap.
The lock is the only memory: it pins digests, and ocx writes it.
To refresh a lock, run `ocx lock`.

## Next steps {#next}

- [Exec form and target form](exec-form-and-targets.md) for what a deferred package means for a target.
- [Run tools in a build step or as targets](../guides/run-tools.md) for `LAZY_MODE` on a call.
- [How find_ocx works](how-it-works.md) for the configure and build steps.
