---
title: Removed names
description: Every name of find_ocx 0.4 that 0.5 refuses, as the exact message the configure prints, with the replacement it names.
---
<!-- doc_type: troubleshooting -->

find_ocx 0.5 refuses a name of 0.4 that it dropped, so that a build never runs on without it.
A silent drop would end a frozen or offline build, or turn `${OCX_TOOLS_RUN} jq` into a bare `jq` that runs whatever the host has.
Every message reads `find_ocx: <what>. Fix: <action>.` and stops the configure.
The tables quote the message and the fix, and [Move from 0.4 to 0.5](../guides/migrate-0-5.md) says what each old form did.

## Error: a keyword of 0.4 is refused {#keywords}

This issue occurs when `ocx_project`, `ocx_package` or `ocx_policy` gets a keyword that 0.5 lacks.
The exact upper-case word is refused before any other argument is read.
So it is never taken for a tool, a group or a package.
The message reads `<command>: <keyword> was removed in find_ocx 0.5`.

| Keyword | Command | Fix |
|---|---|---|
| `NAME` | `ocx_project`, `ocx_package` | `put the name first, as in ocx_project(<name> ...) and ocx_package(<name> PACKAGES <id>...)` |
| `TOML` | `ocx_project` | `use FILE <ocx.toml or its directory>` |
| `LOCK` | `ocx_project` | `drop it, the lock is the ocx.lock beside the project file` |
| `PLATFORM` | `ocx_project` | `use ocx_package(<name> PACKAGES <id>... ROOT PLATFORM <platform>), ocx_project has no platform` |
| `PACKAGE` | `ocx_package` | `use PACKAGES <id>...` |
| `BINS` | `ocx_project`, `ocx_package` | `use TOOLS <tool>..., with TARGETS the names are executables` |
| `PULL` | `ocx_project`, `ocx_package` | `use TARGETS to install at configure, otherwise ocx installs when the build first runs the tool` |
| `NO_ROOT` | `ocx_package` | `drop it, ROOT is opt-in now` |
| `INDEX` | `ocx_package` | `use --index <dir> in OCX_ARGS` |
| `NO_INDEX` | `ocx_package` | `drop it, or use --remote in OCX_ARGS for live lookups` |
| `CONFIG` | `ocx_project`, `ocx_package` | `use --config <file> in OCX_ARGS, or the environment variable OCX_CONFIG` |
| `NO_CONFIG` | `ocx_project`, `ocx_package` | `use the environment variable OCX_NO_CONFIG` |
| `PATCH_SNAPSHOT` | `ocx_project`, `ocx_package` | `use the environment variable OCX_PATCH_SNAPSHOT` |
| `SIGSTORE_TRUSTED_ROOT` | `ocx_policy` | `use the trusted_root key of a sigstore.<fulcio host> table in a config.toml tier, which --config <file> in OCX_ARGS or OCX_CONFIG adds, because ocx reads the root for an install from there` |

## Error: a CMake variable of 0.4 is refused {#variables}

This issue occurs when a CMake variable that 0.4 read is defined, as a normal or a cache variable, when a command of the module runs.
The message reads `the CMake variable <name> is no longer read`, and the fix is the text of the table followed by `, and remove -D<name> (cmake -U<name> clears an entry that a 0.x configure left in the cache)`.
The environment variable of the same name is not refused, because the environment of the build reaches ocx unchanged.
`-DOCX_FROZEN=`, the opt-out of 0.4, is a definition and is refused too.

| Variable | Fix |
|---|---|
| `OCX_INDEX` | `use --index <dir> in OCX_ARGS, or the environment variable OCX_INDEX` |
| `OCX_FROZEN` | `use --frozen in OCX_ARGS, or the environment variable OCX_FROZEN` |
| `OCX_OFFLINE` | `use --offline in OCX_ARGS, or the environment variable OCX_OFFLINE` |
| `OCX_REMOTE` | `use --remote in OCX_ARGS, or the environment variable OCX_REMOTE` |
| `OCX_JOBS` | `use --jobs <n> in OCX_ARGS, or the environment variable OCX_JOBS` |
| `OCX_CONFIG` | `use --config <file> in OCX_ARGS, or the environment variable OCX_CONFIG` |
| `OCX_HOME` | `use the environment variable OCX_HOME` |
| `OCX_NO_CONFIG` | `use the environment variable OCX_NO_CONFIG` |
| `OCX_MIRRORS` | `use the environment variable OCX_MIRRORS` |
| `OCX_INSECURE_REGISTRIES` | `use the environment variable OCX_INSECURE_REGISTRIES` |
| `OCX_DEFAULT_REGISTRY` | `use the environment variable OCX_DEFAULT_REGISTRY` |
| `OCX_MANAGED_CONFIG` | `use the environment variable OCX_MANAGED_CONFIG` |
| `OCX_PATCHES` | `use the environment variable OCX_PATCHES` |
| `OCX_PATCH_SNAPSHOT` | `use the environment variable OCX_PATCH_SNAPSHOT` |
| `OCX_PROJECT_FILE` | `use FILE <ocx.toml or its directory> of ocx_project` |
| `OCX_DEFAULT_PLATFORM` | `use PLATFORM <platform> of ocx_package, with ROOT` |
| `OCX_SIGSTORE_TRUSTED_ROOT` | `use the trusted_root key of a sigstore.<fulcio host> table in a config.toml tier, which --config <file> in OCX_ARGS or OCX_CONFIG adds, because ocx reads the root for an install from there` |
| `OCX_SELF_UPDATE_VERSION` | `use OCX_MODULE_UPDATE_VERSION` |
| `OCX_SELF_UPDATE_URL` | `use OCX_MODULE_UPDATE_URL` |

The command `ocx_self_update()` is refused too, with `ocx_self_update was removed in find_ocx 0.5`.
Call `ocx_module_update()`, which runs in script mode only: `cmake -P cmake/ocx.cmake`.

## Error: a result of 0.4 is read {#results}

This issue occurs when `${...}` or `if(DEFINED ...)` reads `OCX_<NAME>_RUN`, `OCX_<NAME>_RUN_<BIN>`, `OCX_<NAME>_PATHS`, `OCX_<NAME>_CONTENT` or `OCX_<NAME>_ENV_KEYS`.
It applies after `ocx_project(<name> ...)` or `ocx_package(<name> ...)` ran.
A build tree made by 0.4 still holds these as cache entries with old command lines.
The call removes them and then refuses a read, in any directory, function or deferred call.
The message reads `<variable> was removed in find_ocx 0.5`.

| Message (`<what>`) | Fix |
|---|---|
| `OCX_TOOLS_RUN was removed in find_ocx 0.5` | `use ${tools_EXEC} as the command prefix, as in ${tools_EXEC} <tool>, or ocx_get_exec(<out> tools) in another directory; TARGETS gives <name>::<tool> and ROOT gives a prefix` |

The refusal is silent for `$CACHE{...}`, for a read before the call, and for `OCX_<NAME>_ENV_<KEY>` of a key that no cache entry named.

## Error: OCX_BOOTSTRAP=ALWAYS is refused {#always}

This issue occurs when `OCX_BOOTSTRAP` is `ALWAYS`, in any case, as in 0.4.

| Message (`<what>`) | Fix |
|---|---|
| `OCX_BOOTSTRAP is 'ALWAYS', which is neither ON nor OFF` | `ALWAYS was removed: call ocx_bootstrap(FORCE) or set OCX_INSTALL_FORCE=1 to skip the pin, PATH and the cache, or set OCX_BOOTSTRAP to ON or OFF` |

A `file://` manifest or mirror is refused in [Download errors](download-errors.md#urls-and-manifests).
