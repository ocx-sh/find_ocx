---
title: Move from 0.4 to 0.5
description: Every command, keyword and variable of find_ocx 0.4 that 0.5 removed or renamed, what each does now and what replaces it.
---
<!-- doc_type: how-to -->
<!-- doc_tier: everyday -->

find_ocx 0.5 drives ocx 0.7.0 or later, and it refuses an ocx below 0.7.0.
This page lists every name of 0.4 that changed, says what the old form does in 0.5, and gives the replacement.
A row marked refused stops the configure with the quoted text.
A row marked silent is no longer read, and the build gets no message about it.
Every other name of 0.4 that this page lists is refused, and [Removed names](../troubleshooting/removed-names.md) quotes the messages.

You need ocx 0.7.0 or later on the machine that writes the lock.
This page replaces the guide for the move from 0.3 to 0.4, and the pages it names are gone.

## Steps {#steps}

1. Raise ocx to 0.7.0 or later. A 0.6 binary is refused in every row of the discovery order.
2. Run `ocx lock` for each `ocx.toml` with the new ocx. The module checks locks and never writes one.
3. Rewrite the calls with the tables below, and configure.
4. Clear leftovers of the old design. `cmake -UOCX_EXECUTABLE` drops a cached path that the old module wrote as a result, and `cmake -U<name>` drops any other entry a refusal names.
5. Search your tree for the old names, so none is left behind. A refusal stops the configure at the first one it meets, and the search finds the rest, in CMake files, presets, CI workflows and scripts.

<!-- doc-norun: a search of your own tree, the pattern lists the old names of the tables below -->

```bash-norun
grep -rnE 'OCX_[A-Za-z0-9_]+_(RUN|PATHS|ENV_|CONTENT)|OCX_(INDEX|FROZEN|DEFAULT_PLATFORM|PROJECT_FILE|PULL|ALLOW_FLOATING|REFRESH)|OCX_VERSION_STRING|OCX_BOOTSTRAP=ALWAYS|ocx_index|ocx_(project|package)\(NAME|\b(BINS|NO_ROOT|NO_INDEX|PATCH_SNAPSHOT)\b|OCX_(HOME|OFFLINE|JOBS|REMOTE|MIRRORS|INSECURE_REGISTRIES|DEFAULT_REGISTRY|MANAGED_CONFIG|PATCHES|SIGSTORE_TRUSTED_ROOT|CONFIG|NO_CONFIG)\b' --exclude-dir=.git --exclude-dir=build .
```

<!-- /doc-norun -->

## Getting ocx {#getting-ocx}

| Old (0.4) | 0.5 |
|---|---|
| The first `include(ocx)` command downloads a pinned ocx | Only on request, with `ocx_bootstrap()` or `OCX_BOOTSTRAP=ON`. Nothing found and no permission is refused: `no usable ocx found ... Fix: add ocx_bootstrap() to the project, or pass -DOCX_BOOTSTRAP=ON, or set OCX_EXECUTABLE`. |
| Floor ocx 0.6 | ocx 0.7.0 or later. A candidate below it is rejected, and the download of a version below it is refused. |
| `OCX_BOOTSTRAP=ALWAYS` | Refused: `OCX_BOOTSTRAP is 'ALWAYS', which is neither ON nor OFF`, and the fix names `ocx_bootstrap(FORCE)` and `OCX_INSTALL_FORCE=1`. Use `OCX_INSTALL_VERSION` to pin. |
| `ocx_bootstrap(DIST_MANIFEST <file>)` and a `file://` manifest or mirror | Refused: `ocx_bootstrap: unexpected arguments: DIST_MANIFEST;<file>` and `is not an https URL`. Serve the manifest over https with `OCX_INSTALL_DIST_URL`, or name the binary with `OCX_EXECUTABLE`. For a local ocx the `file://` message names the pair `OCX_INSTALL_BINARY` and `OCX_INSTALL_BINARY_SHA256`. |
| A relative path in `OCX_BOOTSTRAP_CACHE` or `OCX_INSTALL_CA_BUNDLE` | Refused: `the ocx cache root '<path>' is not an absolute path without a semicolon` and `OCX_INSTALL_CA_BUNDLE=<path> is not a file`. Pass an absolute path. |
| The cache of bootstrapped binaries under `find_ocx`, and the `<build>/_ocx/cache` fallback | The module keeps its files in `find_ocx/v1` below the cache root. A host with no cache directory has no fallback in the build tree: the download is refused until you set `OCX_BOOTSTRAP_CACHE`. |
| `OCX_EXECUTABLE` as a cached result | An input only. The results are `ocx_EXECUTABLE`, `ocx_VERSION`, `ocx_VERSION_FULL` and `ocx_SOURCE`. A read that expects the old result is silent. |
| `OCX_VERSION_STRING` and the other results of `find_package(ocx)` | `ocx_FOUND`, `ocx_EXECUTABLE`, `ocx_VERSION`, `ocx_VERSION_FULL` and `ocx_SOURCE`. The target `ocx::ocx` stays. The old names are silent. |

## Projects and packages {#projects-packages}

| Old (0.4) | 0.5 |
|---|---|
| `ocx_project(NAME <n> ...)` | `ocx_project(<name> ...)`, the name first, and never a keyword: `ocx_project(NAME TOOLS BINS jq)` becomes `ocx_project(tools TOOLS jq)`. The old form is refused: `ocx_project: NAME was removed in find_ocx 0.5`. |
| `TOML <file>` and `LOCK <file>`, and the variable `OCX_PROJECT_FILE` | `FILE <ocx.toml or its directory>`, and the lock is the `ocx.lock` beside it. The keywords and the variable are refused. |
| `BINS <tool>...` | `TOOLS <tool>...`. With `TARGETS` the names are executables. A call that only uses `${<name>_EXEC}` drops `BINS` and names the tool after the prefix. Refused: `ocx_project: BINS was removed in find_ocx 0.5`. |
| `PLATFORM <p>` on a project | Refused: `ocx_project: PLATFORM was removed in find_ocx 0.5`. Use `ocx_package(... ROOT PLATFORM <p>)` for content of another platform. |
| `PULL` keyword and `OCX_PULL` | Both are refused: `ocx_project: PULL was removed in find_ocx 0.5` and `OCX_PULL was removed: configure moves no package bytes`. Use `TARGETS`, a build, or `ocx pull`. |
| `CONFIG`, `NO_CONFIG` and `PATCH_SNAPSHOT` | Refused on `ocx_project` and `ocx_package`. The environment of the build reaches ocx, so use `--config <file>` in `OCX_ARGS`, or the environment variable of the same name. |
| `ocx lock --check` on every call | One `ocx status` per project file. A stale or missing lock is refused with `run: ocx --project <dir> lock`. |
| `OCX_<NAME>_RUN` and `OCX_<NAME>_RUN_<BIN>` | `<name>_EXEC`, one prefix per call, and the tool name follows it. A read after the call is refused: `OCX_TOOLS_RUN was removed in find_ocx 0.5`. The call also removes the entries that a 0.4 build tree cached, so `${OCX_TOOLS_RUN} jq` never runs an old command line. |
| `OCX_<NAME>_PATHS`, `OCX_<NAME>_ENV_<KEY>`, `OCX_<NAME>_ENV_KEYS` and `OCX_<NAME>_CONTENT` | `TARGETS` for tools and `ROOT` for prefixes. The old names are refused as the row above says, except `OCX_<NAME>_ENV_<KEY>` of a key that no cache entry named, and a read through `$CACHE{...}` or before the call. |
| `ocx_package(NAME <n> PACKAGE <id> ...)` | `ocx_package(<name> PACKAGES <id>...)`. The old form is refused: `ocx_package: NAME was removed in find_ocx 0.5`. |
| `BINS`, `NO_ROOT`, `INDEX`, `NO_INDEX`, `PULL`, `CONFIG`, `NO_CONFIG` and `PATCH_SNAPSHOT` after `PACKAGES` | Refused: `ocx_package: <keyword> was removed in find_ocx 0.5`. Use `TOOLS` with `TARGETS`, and `ROOT` only when you need `<name>_ROOT`. A call that only uses the exec prefix drops `BINS` and names the tool after it. |
| `<name>_ROOT` set by default | Set only with `ROOT`. |
| Same `NAME` twice with different arguments is an error | A second call with the same `<name>` is allowed. For `TARGETS`, a different file for the same `<name>::<tool>` is refused. |

## Resolution and freezing {#freezing}

| Old (0.4) | 0.5 |
|---|---|
| Floating-tag error and `OCX_ALLOW_FLOATING` | Refused: `OCX_ALLOW_FLOATING was removed: the module no longer polices floating tags`. Pin with the lock, or for `ocx_package` with an `@sha256` digest, and freeze with `OCX_ARGS`. |
| `OCX_REFRESH` and the memoized results | Refused: `OCX_REFRESH was removed: the module keeps no resolution memo across configures`. Refresh a lock with `ocx lock`, or add `--remote` to `OCX_ARGS`. |
| `ocx_index(FIND)` and `ocx_index(UPDATE_COMMAND ...)` | Refused: `ocx_index was removed in find_ocx 0.5`. Freeze with the lock, or pass `--index <dir>` and `--frozen` through `OCX_ARGS`. `ocx index update --index <dir> <package>...` refreshes an index snapshot. |
| `ocx_self_update()` | Refused: `ocx_self_update was removed in find_ocx 0.5`. Call `ocx_module_update()` with `cmake -P cmake/ocx.cmake`. ocx owns the words self update for its own binary. |
| `OCX_SELF_UPDATE_VERSION` and `OCX_SELF_UPDATE_URL` | Refused: `the CMake variable OCX_SELF_UPDATE_VERSION is no longer read`, also in `cmake -P`. Use `OCX_MODULE_UPDATE_VERSION` and `OCX_MODULE_UPDATE_URL`. |
| `OCX_INDEX` and `OCX_FROZEN` | Refused: `the CMake variable OCX_INDEX is no longer read`. Use `OCX_ARGS`, as in [Build offline or frozen](offline-and-frozen.md), or the environment variable. |
| `OCX_DEFAULT_PLATFORM` | Refused as the row above says. Pass `PLATFORM` to `ocx_package`. |
| `OCX_AUTH_*` and `OCX_MIRRORS` handled by the module | The module reads none of them. ocx reads them from the environment of the build. |
| The CMake variables `OCX_HOME`, `OCX_OFFLINE`, `OCX_JOBS`, `OCX_REMOTE`, `OCX_MIRRORS`, `OCX_INSECURE_REGISTRIES`, `OCX_DEFAULT_REGISTRY`, `OCX_MANAGED_CONFIG`, `OCX_PATCHES`, `OCX_CONFIG`, `OCX_NO_CONFIG`, `OCX_PATCH_SNAPSHOT` and `OCX_SIGSTORE_TRUSTED_ROOT` | Refused when defined, as a normal or a cache variable, so a preset with `OCX_OFFLINE=ON` stops the configure instead of leaving the build online. Only the environment of the build reaches ocx, so export the variable there. A root flag goes through `OCX_ARGS`, for example `--offline`. |
| `ocx_policy` called twice with different keywords, and the call placed before the first `ocx_project` | 0.4 made a differing repeat a fatal error and wanted the call first. In 0.5 a later call replaces the earlier one and applies to the commands that follow, and a call without keywords withdraws the policy. Nothing is refused. |
| `ocx_policy(SIGSTORE_TRUSTED_ROOT <file>)` | Refused: `ocx_policy: SIGSTORE_TRUSTED_ROOT was removed in find_ocx 0.5`. ocx 0.7 reads the root of an install from the `trusted_root` key of a `sigstore.<fulcio host>` table in a `config.toml` tier, and `OCX_SIGSTORE_TRUSTED_ROOT` reaches `ocx package verify` and `ocx package sbom` only. |
| The table of hints for exit codes 64 to 87 | Three mapped cases: 75, 74 with an `extra_ca_` detail and the two lock slugs. Every other code prints the message of ocx. |

## Next steps {#next-steps}

- [Add or change a pinned tool](add-a-tool.md) to write the new locks.
- [Build offline or frozen](offline-and-frozen.md) for what replaced the index snapshot.
- [Switch verification off on purpose](policy.md) for `ocx_policy`.
- [Configure errors](../troubleshooting/configure-errors.md) quotes every refusal named here.
