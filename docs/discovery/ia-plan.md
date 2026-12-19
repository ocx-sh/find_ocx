# find_ocx 1.0 documentation: information architecture plan

This plan replaces the plan for the 0.4 module. It describes the page set, the examples, the recordings and the deletions of the docs package of the 1.0 rewrite (ocx 0.7.0 or later).
The next agents work from this file. The code decides: where `ocx.cmake` and its rst block disagree, the code wins and the rst is fixed in the same commit.

`use-cases.yaml`, `notes.md` and `friction-logs/` describe the 0.3 module and its API. They stay as evidence of what readers tried to do, and nothing in them is a source of truth for 1.0. This file is.

- Product shape `library`, wrapper over a CLI. Ranking signal: friction-log severity from the 0.3 logs (no issues, no telemetry, no search logs). Tasks T01 to T15 keep their ids; T16 is new.
- Tier is dependency order, not rank. The entry task is T02. The reader needs ocx on PATH once to write the lock (see O1 below); the project then commits the lock, and a teammate or a CI runner needs only CMake plus one of the ways to get ocx.
- Published pages describe the released module (1.0 with ocx 0.7.0 or later). No word about a canary in a page, an example, the README or a cast. Tests and recordings run today against the canary through `OCX_EXECUTABLE`, a PATH entry, or the `OCX_INSTALL_BINARY` pair: harness detail, never page content.

## Rules that every page carries

These are the owner's design rules. A page that touches one states it in the module's own words.

1. ocx itself downloads only when the project asks: `ocx_bootstrap()` or `OCX_BOOTSTRAP=ON`. Otherwise configure fails and names the fix. `OCX_BOOTSTRAP=OFF` forbids it even then.
2. The module forces no mode. Lazy, frozen and offline are the caller's choice through `ocx.toml`, the environment, `OCX_ARGS` or an argument. ocx's own default applies otherwise.
3. Tools download through the ocx store when the build first uses them (run form). Configure moves no package bytes. `TARGETS`, `ROOT`, `ocx_toolchain` and `ocx_dependency_provider` install at configure.
4. Verification is switched off only by `ocx_policy()`. An ambient `OCX_NO_VERIFY` or `OCX_ALLOW_YANKED` is dropped.
5. A mirror is anonymous read, and the sha256 of the embedded snapshot (or a `<sha256>.json` manifest name) is the security boundary. A mirror moves bytes and never alters them.
6. The module never retries an ocx call, never writes a lock, never calls `ocx lock`, `ocx pull` or `ocx install`.
7. Presets in examples use schema version 6 or lower (CMake 3.25 is the floor).

## Target tree and sidebar

Base `/integrations/cmake/`. Six groups, as `site/sidebar.mjs` has them today. `check-anchors.mjs` fails when a page is in no group or a group entry has no page. The pages under `reference/commands/` are reached from the commands page, not the sidebar.

```text
Get started   [first-steps]  index.md (landing) · tutorial.md (tutorial)
Everyday      [everyday]     guides/index.md (landing) · add-a-tool · run-tools · find-package · get-ocx · update-vendored · migrate-1-0
Integrate     [integration]  download-ocx · ci · offline-and-frozen · cross-build · toolchain-include · compiler-from-a-package · chain-a-provider · policy
Concepts                     how-it-works · entry-points · lazy-vs-eager · run-form-and-targets · trust · env-and-config
Troubleshooting              configure-errors · download-errors · exit-codes
Reference     (generated)    commands · variables · findocx · commands/<nine pages>
```

Sidebar labels (verb first for a how-to, a noun for the rest):

| Link | Label |
|---|---|
| `/guides/add-a-tool/` | Add or change a pinned tool |
| `/guides/run-tools/` | Run tools in a build step or as targets |
| `/guides/find-package/` | Make find_package see a package |
| `/guides/get-ocx/` | Tell the module which ocx to use |
| `/guides/update-vendored/` | Update the vendored files |
| `/guides/migrate-1-0/` | Move from 0.4 to 1.0 |
| `/guides/download-ocx/` | Download ocx, through a mirror if you need one |
| `/guides/ci/` | Reproduce the build in CI |
| `/guides/offline-and-frozen/` | Build offline or frozen |
| `/guides/cross-build/` | Cross-build with the content of another platform |
| `/guides/toolchain-include/` | Provide tools and packages before project() |
| `/guides/compiler-from-a-package/` | Use a compiler from a package |
| `/guides/chain-a-provider/` | Keep your own dependency provider |
| `/guides/policy/` | Switch verification off on purpose |
| `/concepts/how-it-works/` | How find_ocx works |
| `/concepts/entry-points/` | Three entry points |
| `/concepts/lazy-vs-eager/` | When packages install |
| `/concepts/run-form-and-targets/` | Run form and target form |
| `/concepts/trust/` | What is verified |
| `/concepts/env-and-config/` | Environment and arguments |
| `/troubleshooting/configure-errors/` | Configure errors |
| `/troubleshooting/download-errors/` | Download errors |
| `/troubleshooting/exit-codes/` | Exit codes |

Slugs match titles. `migrate-1-0` replaces `migrate-04`. `pin-and-freeze`, `pin-digests`, `mirror`, `mirror-packages`, `policy-and-config`, `reproducible-first` and `module-conflicts` are gone (see the delete list).

First-steps contract for T02: one precondition sentence above the first fence (CMake 3.25 or later, ocx 0.7.0 or later on PATH to write the lock, network access to the registry or a mirror), then at most 4 fenced blocks from the heading that introduces the runnable snippet to the first block that shows `jq` output. The tutorial keeps type `tutorial`: the reader assembles four interacting parts (vendored module, tool list plus lock, `ocx_project` result, a build target).

The refusal format is the spine of troubleshooting: every module refusal reads `find_ocx: <what>. Fix: <one action>.` (`__ocx_refuse`). Pages quote the message text from `ocx.cmake` or from a test, never paraphrase it.

## Coverage table

| Task | Rank | Tier | Page(s) | Verdict |
|---|---|---|---|---|
| T01 make the build find a library or tool that the build itself provisioned | 1 | everyday | `guides/find-package.md`, `guides/toolchain-include.md` | rewrite, new |
| T02 run a specific version of a tool from a build step on a machine that does not have it | 2 | first-steps | `tutorial.md` | rewrite |
| T03 configure and build behind a corporate mirror or with no network, credentials out of build outputs | 3 | integration | `guides/download-ocx.md`, `guides/offline-and-frozen.md`, `concepts/env-and-config.md` | new, rewrite |
| T04 build for another platform using that platform's content from the same pins | 4 | integration | `guides/cross-build.md` | rewrite |
| T05 add or change a pinned tool and get the build green for everyone | 5 | everyday | `guides/add-a-tool.md` | rewrite |
| T06 freeze what a moving tag means and refresh it on purpose | 6 | everyday | `guides/add-a-tool.md` (`ocx lock`), `guides/offline-and-frozen.md` (`--frozen`, `--index`) | rewrite, new |
| T07 same tool versions in CI on three systems as on a laptop, fail early | 7 | integration | `guides/ci.md` | rewrite |
| T08 get a nested configure to succeed when another build launches it | 8 | integration | `guides/get-ocx.md` (inherited pin), `troubleshooting/configure-errors.md` | merge |
| T09 use an ocx already installed, tell which binary a configure will run | 9 | everyday | `guides/get-ocx.md`, `concepts/entry-points.md` | new, rewrite |
| T10 move the vendored files to another release and verify what arrived | 10 | everyday | `guides/update-vendored.md` | rewrite |
| T11 tell when a configure touches the network | 11 | everyday | `concepts/lazy-vs-eager.md`, `concepts/run-form-and-targets.md` | rewrite, new |
| T12 map a failed configure or an unfamiliar warning to its cause and fix | 12 | everyday | `troubleshooting/*` | rewrite, new |
| T13 apply organisation-wide download rules to every build | 13 | integration | `guides/policy.md`, `guides/download-ocx.md`, `concepts/env-and-config.md` | new |
| T14 move a project from the previous release to the new one | 14 | everyday | `guides/migrate-1-0.md` | new |
| T15 look up one signature or one variable | 15 | everyday | `reference/**` | regenerate |
| T16 use tools and packages before `project()` with an unedited `CMakeLists.txt` | new | integration | `guides/toolchain-include.md`, `guides/compiler-from-a-package.md`, `guides/chain-a-provider.md` | new |

T08 changes meaning. The 0.4 nested-configure error came from `OCX_FROZEN` and `OCX_INDEX` inheritance, which no longer exist. Its 1.0 form is an inherited `OCX_BINARY_PIN` or a stale cached `OCX_EXECUTABLE`, and both are refusals with a fix.

## Pages

Action: rewrite (same path, new content), regenerate (a stub whose body port-docs builds from the rst), delete, keep, new. Every `how-to`, `tutorial` and `landing` carries `doc_tier`; no other type does. Declarations are HTML comments inside the first 12 lines, after the front matter, as today. Snippets come only from tested files (`examples/`, cast scripts and their fixtures); a page quotes no CMake that no test runs. Fences that are not backed by a file are `*-norun` with a stated reason.

### Get started

| Page | Action | Type, tier | Must cover |
|---|---|---|---|
| `index.md` | rewrite | landing, first-steps | One snippet from `examples/tutorial`. Why not install the tool first. Four ways to start (tutorial, get ocx, run tools, migrate). Which entry point fits. No 0.4 words. |
| `tutorial.md` | rewrite | tutorial, first-steps | Precondition sentence. Vendor the two files; `ocx.toml` with `jq`; `ocx_project(dev)` and `${dev_RUN}`; `ocx lock`, configure, build. Cast `tutorial/first-configure`. What the reader built: configure moved no package, the first build use installed jq. Next steps. |

### Everyday

| Page | Action | Type, tier | Must cover |
|---|---|---|---|
| `guides/index.md` | rewrite | landing, everyday | Hub: change what the build runs, control which ocx runs, upgrade, when a configure surprises you. Links only; no 0.4 words. |
| `guides/add-a-tool.md` | rewrite | how-to, everyday | Edit `ocx.toml`, groups. `ocx lock` (the module never writes it). Stale or missing lock refusal and its fix (`run: ocx --project <dir> lock`). `GROUPS`, `TOOLS`, unknown group, unknown tool, a tool of another group (messages quoted). Lock edits rerun configure; a lock created later needs a manual reconfigure. Casts `stale-lock`, `tool-typo`. |
| `guides/run-tools.md` | new | how-to, everyday | `ocx_project`, `ocx_package`, `${name}_RUN` in `add_custom_command`, `add_custom_target`, `add_test`, `execute_process`, `cmake -P`. `ocx_get_run` across directories. `EXEC_OPTIONS` (`--pinned`, `--clean`), `LAZY_MODE`. `TARGETS` and `<name>::<tool>` with `TOOLS` filter. A call in a function and in `add_subdirectory`. Choose between the forms by linking to the concept page. |
| `guides/find-package.md` | rewrite | how-to, everyday | `ocx_package(... ROOT)`; `<name>_ROOT`; `find_package(Python3)` over a package; `find_program(... HINTS ${name}_ROOT)`; why `find_program` ignores `_ROOT`; `<name>_DIR` dropped on a change; `PLATFORM` with `ROOT`; deferred package refusal and `LAZY_MODE never`. No package ships a CMake config today: say that prefixes serve CMake's own Find modules. Cast `find-program`. |
| `guides/get-ocx.md` | new | how-to, everyday | The discovery order, one section per source: `OCX_EXECUTABLE` (no fallback; `cmake -UOCX_EXECUTABLE` for a stale cached value), `OCX_INSTALL_BINARY` with `OCX_INSTALL_BINARY_SHA256`, inherited `OCX_BINARY_PIN` (what the message says and its two fixes), PATH (rejected candidates are skipped and listed), the module's cache (`OCX_BOOTSTRAP_CACHE`), download (link to `download-ocx`). `OCX_INSTALL_VERSION` as a requirement on every row. Read `ocx_SOURCE`, `ocx_VERSION`, `ocx_EXECUTABLE`. `find_package(ocx)` and `ocx::ocx`. Write the first lock with a downloaded ocx (cast at release). `.bat` and `.cmd` refused. |
| `guides/update-vendored.md` | rewrite | how-to, everyday | `cmake -P cmake/ocx.cmake`, `OCX_SELF_UPDATE_VERSION`, `OCX_SELF_UPDATE_URL` with its version requirement, what is verified (SHA256SUMS from the same host: corruption, not a forged pair), rollback, `.ocx-self-update-tmp`, one copy per build. Quote the printed line `find_ocx: <old> -> <new> (<tag>)`. Backed by `tests/cases_selfupdate.py`. |
| `guides/migrate-1-0.md` | new | how-to, everyday | One row per removed or renamed name (table below), then steps: raise ocx to 0.7.0, regenerate locks with `ocx lock`, rewrite calls, drop `-DOCX_EXECUTABLE` leftovers. Says what each old name does now: refusal with its text, or silent. |

### Integrate

| Page | Action | Type, tier | Must cover |
|---|---|---|---|
| `guides/download-ocx.md` | new | how-to, integration | `ocx_bootstrap()` and `OCX_BOOTSTRAP=ON/OFF`; `VERSION`, `TRIPLE`, `FORCE`/`OCX_INSTALL_FORCE`; target per host (musl, apple-darwin, gnullvm); `OCX_INSTALL_MIRROR_URL` (`<mirror>/<tag>/<filename>`, anonymous read, https only, no `@`); `OCX_INSTALL_DIST_URL` and the `<sha256>.json` name (a warning for any other name); `OCX_INSTALL_CA_BUNDLE` and its forwarding as `OCX_EXTRA_CA_CERTS`; `OCX_BOOTSTRAP_CACHE`, caching it in CI; three attempts on transport failure. Until 0.7.0 is in the snapshot the default download refuses (the page describes the released state; the refusal text is in `download-errors`). Cast `mirror` at release. |
| `guides/ci.md` | rewrite | how-to, integration | One ocx per runner (setup-ocx or a pinned download), the same lock on three systems, `OCX_HOME` cache, `ocx pull` is not the module's job (use `TARGETS` or a build), the offline second configure. Snippet `examples/ci/github-actions.yml#workflow` (actionlint-checked). |
| `guides/offline-and-frozen.md` | new | how-to, integration | `OCX_ARGS` (`--offline`, `--frozen`, `--index <dir>`) as list, in a preset or the environment (`OCX_ARGS="--offline;--frozen"`; a space makes one argument); read at configure and written into the build files; `OCX_LAZY_MODE` and `lazy-mode` in `ocx.toml` as the caller's choice; warm store then offline configure and build; `--quiet` refusal. Cast `frozen-offline`. |
| `guides/cross-build.md` | rewrite | how-to, integration | `ocx_package(<name> PACKAGES ... ROOT PLATFORM linux/arm64)` in a toolchain file; the root becomes `CMAKE_FIND_ROOT_PATH`; find-root modes; a target-platform package is content, not runnable (`PLATFORM` needs `ROOT`); a toolchain file is read again per compiler probe, so state is global. Example `examples/cross_build`. Cast `target-root`. |
| `guides/toolchain-include.md` | new | how-to, integration | The include file (three lines) and the preset that lists it in `CMAKE_PROJECT_TOP_LEVEL_INCLUDES` (schema 6); the module never sets that variable; `ocx_toolchain(GROUPS ...)` (PATH rows to `CMAKE_PROGRAM_PATH`, prefixes to `CMAKE_PREFIX_PATH`), `ocx_dependency_provider(GROUPS ...)` (binding name equals the `find_package` name, case as written, `<X>_ROOT` set, others fall through); `FILE`, `LAZY_MODE`; the groups are required; both run inside the first `project()` only; ocx comes from discovery or `OCX_BOOTSTRAP=ON`; lock check before languages are enabled; the install happens at configure. Example `examples/toolchain`. Cast `preset`. |
| `guides/compiler-from-a-package.md` | new | how-to, integration | The recipe that names the compiler in the include file after `ocx_toolchain` (`find_program(... NO_CACHE REQUIRED)`, `CMAKE_C_COMPILER`, `CMAKE_C_COMPILER_ARG1 cc` for zig). The limits, each with its cause: the generator's `ninja` is looked up before the include file runs (on PATH or `CMAKE_MAKE_PROGRAM`); a compiler named in the preset needs `--fresh` on every later preset call; `CC` in a preset's `environment` does not use `CMAKE_PROGRAM_PATH`; a changed group needs `--fresh`; do not list the include file in `CMAKE_TRY_COMPILE_PLATFORM_VARIABLES`; a lazy choice refuses; a tool that needs the composed environment is an entry point or runs through `<name>_RUN`. Example `examples/toolchain_compiler`. |
| `guides/chain-a-provider.md` | new | how-to, integration | CMake allows one provider per configure; call `ocx_dependency_provider` first, register your own after, call `ocx_provide_dependency(<served> <method> <name>)` for the names you do not serve, run `find_package(... BYPASS_PROVIDER)` yourself. Refusals: called twice, called before the provider. Example `examples/toolchain` (second preset `chained`). |
| `guides/policy.md` | new | how-to, integration | `ocx_policy(ALLOW_UNVERIFIED)`, `ALLOW_YANKED`; applies to later commands in every directory; a second call with fewer keywords withdraws; ambient `OCX_NO_VERIFY` and `OCX_ALLOW_YANKED` are dropped; a shim started by `TARGETS` is not governed by it. Why it weakens the build. Backed by the `verify_*`, `yanked_allowed` and `calls_get_policy` cases. |

### Concepts

| Page | Action | Must cover |
|---|---|---|
| `concepts/how-it-works.md` | rewrite | The module holds no OCX logic: four things it resolves (binary, host target for a download, argv, report fields). What runs at configure and at build. Global properties, not the cache. |
| `concepts/entry-points.md` | rewrite | Three entry points: the commands after `include(ocx)`, `find_package(ocx)`, and the top-level include file. When each fits. Result variables and `ocx::ocx`. Under `cmake -P`: what works and what refuses. |
| `concepts/lazy-vs-eager.md` | rewrite | What ocx does under its default (first call installs the selected group) against a lazy choice (only the package that runs); who chooses (`ocx.toml`, environment, `LAZY_MODE`); the table of which command installs when; no reconfigure memo exists. |
| `concepts/run-form-and-targets.md` | new | The run form (cost of about 15 to 25 ms per call, composed environment exact, parallel first uses safe, no configure install) against `TARGETS` (direct file, no composed environment, shim needs `OCX_BINARY_PIN` or ocx on PATH and the same `OCX_HOME`, one warning, imported target is global). `<project>/.ocx/toolchain/` and `OCX_TOOLCHAIN_DIR` for a read-only source tree. |
| `concepts/trust.md` | new (replaces `reproducible-first`) | The root of trust per route: embedded snapshot sha256; `<sha256>.json` manifest; custom manifest rests on TLS (rows for releases the snapshot knows must match it); a mirror moves bytes; the handshake proves compatibility not origin; the cache is not a trust boundary; locks pin digests, written by ocx; the self-update SHA256SUMS trust. Anonymous-read mirrors. |
| `concepts/env-and-config.md` | rewrite | What the module sets on every ocx call (`OCX_BINARY_PIN`, `OCX_NO_PROJECT` for projects, four build-tool defaults and how a variable or the environment overrides them, `OCX_QUIET=0` for JSON reads, policy entries, the CA bundle); what it inherits untouched (credentials, proxies, `OCX_HOME`, mirrors, `OCX_LAZY_MODE`, `OCX_OFFLINE`); a CMake variable beats the environment variable, empty counts as unset; `-D` stays in the cache until `-U` or `--fresh`; a `;` is refused. |

### Troubleshooting

| Page | Action | Must cover |
|---|---|---|
| `troubleshooting/configure-errors.md` | rewrite | Keyed by the `<what>` text of a refusal, each with cause, fix, the quoted message: no usable ocx (the list of rejected candidates); inherited pin rejected; `OCX_EXECUTABLE` rejected; stale or missing lock; unknown group; unknown tool; project file missing; deferred package with `ROOT` or `ocx_toolchain`; target name collision; `TOOLS` without `TARGETS`; include-file commands called outside the first `project()`, in `try_compile`, twice; provider not registered; semicolon or empty argument; second copy of `ocx.cmake` at another version; removed names. |
| `troubleshooting/download-errors.md` | new | The refusals of the download path: not https, credentials in a URL, manifest too large or not schema 1, no such version, below the floor (its route list), no row for the target, bad sha256 or segments, archive member checks, binary not a regular file, cache lock, redirect to http, tamper, "downloaded ocx was rejected". Anonymous-read mirror failures look like network errors. |
| `troubleshooting/exit-codes.md` | rewrite | What the module maps: 75 (`transient, run again`), 74 with an `extra_ca_` detail (the empty `OCX_EXTRA_CA_CERTS` fix), `lock_missing` (78) and `lock_stale` (65) (the `ocx lock` fix), every other code (the cause ocx names). The codes seen on ocx 0.7.0 with their cause (64, 65, 78, 79, from `.agents/research/ocx-0.7-contract.md`). The build-time collision: 64, 65, 78 and 79 are also exit codes of tools, and exit 65 from a name that resolves nowhere. Forwarded child codes. No retry. |

### Reference (generated)

| Page | Action | Notes |
|---|---|---|
| `reference/commands.md` | regenerate | Description line lists nine commands. Body from `ocx.cmake`. |
| `reference/variables.md` | regenerate | Body from `.. variable::` entries; see the rst additions below. |
| `reference/findocx.md` | regenerate | Body from `Findocx.cmake`. |
| `reference/commands/ocx_bootstrap.md`, `ocx_project.md`, `ocx_package.md`, `ocx_policy.md`, `ocx_self_update.md` | regenerate | Stubs keep `<!-- cmake: command <name> -->`; descriptions refreshed. |
| `reference/commands/ocx_get_run.md`, `ocx_toolchain.md`, `ocx_dependency_provider.md`, `ocx_provide_dependency.md` | new | Same stub shape. |
| `reference/commands/ocx_index.md` | delete | Command removed. |

The docs gate ratchets generated pages (`site/docs-baseline.json`, all zeros). New generated pages that produce findings are fixed in the rst, not baselined.

### Repository documents

| File | Action | Must cover |
|---|---|---|
| `README.md` | rewrite | `readme` type. Intro, quick start with the same two fences as `examples/tutorial` (a doc test compares them), where the docs are, examples list (new set), testing section without "dogfoods find_ocx" (the harness no longer includes the module to provision anything), license. |
| `CONTRIBUTING.md` | rewrite the stale parts | "3.15+", "CACHE INTERNAL result variables", `OCX_AUTH_*`, the example run, the pin-moves-with-snapshot text stays. |
| `CHANGELOG.md` | keep | Generated by git-cliff at release. Never hand-edited. |

## Rows of the migration page

One row per name. Column "Now": the replacement, or what the old form does. Rows marked (silent) are not refused by the code today; see Findings.

| Old (0.4) | 1.0 |
|---|---|
| automatic download of a pinned ocx at the first `include(ocx)` | Only on request: `ocx_bootstrap()` or `OCX_BOOTSTRAP=ON`. Nothing found and no permission: configure fails and names the fix. |
| floor ocx 0.6.x | ocx 0.7.0 or later. A 0.6 binary is refused in every row. |
| `OCX_BOOTSTRAP=ALWAYS` | Refused: "neither ON nor OFF". Use `OCX_INSTALL_FORCE` or `ocx_bootstrap(FORCE)`, and `OCX_INSTALL_VERSION` to pin. |
| `ocx_bootstrap(DIST_MANIFEST <file>)`, `file://` manifest or mirror | Removed. `OCX_INSTALL_DIST_URL` is https only; a local file is served over https or replaced by `OCX_EXECUTABLE`. |
| `OCX_EXECUTABLE` as a result (cached) | An input only; results are `ocx_EXECUTABLE`, `ocx_VERSION`, `ocx_VERSION_FULL`, `ocx_SOURCE`. A stale cached value: `cmake -UOCX_EXECUTABLE`. |
| Findocx result `OCX_VERSION_STRING` and friends | `ocx_FOUND`, `ocx_EXECUTABLE`, `ocx_VERSION`, `ocx_VERSION_FULL`, `ocx_SOURCE`; target `ocx::ocx` stays. |
| `ocx_project(NAME <n> ...)` | `ocx_project(<name> ...)`, name positional. The 0.4 form is read as a name `NAME` (see Findings). |
| `ocx_project(TOML f)`, `LOCK f` | `FILE <ocx.toml or dir>`; the lock is `ocx.lock` beside it. `OCX_PROJECT_FILE` is no longer read. (silent) |
| `ocx_project(BINS ...)` | `TOOLS ...` (names that must be bindings; with `TARGETS`, the executable names). |
| `ocx_project(PLATFORM p)` | Refused by the usage message for projects. `ocx_package(... ROOT PLATFORM p)` for foreign content. |
| `ocx_project(PULL)`, `OCX_PULL` | `OCX_PULL` is refused with its fix. A `PULL` keyword is refused by the usage message of the command. Use `TARGETS`, a build, or `ocx pull` by hand. |
| `ocx_project(CONFIG f)`, `NO_CONFIG`, `PATCH_SNAPSHOT p` | Refused by the usage message. The environment of the build reaches ocx; ocx's own configuration applies. |
| every call runs `ocx lock --check` | One `ocx status` per project file; a stale or missing lock is a refusal with `run: ocx --project <dir> lock`. |
| `OCX_<NAME>_RUN`, `OCX_<NAME>_RUN_<BIN>` | `<name>_RUN`, one prefix per call; the tool name follows it in the command. (silent) |
| `OCX_<NAME>_PATHS`, `_ENV_<KEY>`, `_ENV_KEYS`, `_CONTENT` | `TARGETS` for tools, `ROOT` for prefixes. (silent) |
| `ocx_package(NAME n PACKAGE id ...)` | `ocx_package(<name> PACKAGES id...)`. |
| `ocx_package(BINS ...)`, `NO_ROOT`, default `<name>_ROOT` | `TOOLS` with `TARGETS`; `<name>_ROOT` only with `ROOT`. |
| `ocx_package(INDEX d)`, `NO_INDEX`, variable `OCX_INDEX` | The keywords are refused by the usage message; the variable is no longer read (silent). Freeze with the lock and `OCX_ARGS` (`--index <dir>`, `--frozen`). |
| floating tag error, `OCX_ALLOW_FLOATING` | Refused. Pin with the lock; freeze with `OCX_ARGS`. |
| `OCX_REFRESH`, memoized results | Refused. No memo exists; refresh a lock with `ocx lock`; `--remote` through `OCX_ARGS`. |
| `ocx_index(FIND)`, `UPDATE_COMMAND` | Refused: "ocx_index was removed in find_ocx 1.0". |
| `OCX_FROZEN`, `OCX_DEFAULT_PLATFORM` as module variables | No longer read (silent). Pass `OCX_ARGS`; `OCX_OFFLINE` and `OCX_LAZY_MODE` are inherited by ocx as they are. |
| `OCX_AUTH_*`, `OCX_MIRRORS` handled by the module | Inherited by ocx from the environment; the module reads none of them. |
| `ocx_policy(SIGSTORE_TRUSTED_ROOT f)` | Refused as an unexpected argument. `ocx_policy([ALLOW_UNVERIFIED] [ALLOW_YANKED])` only. |
| exit-code hint table 64 to 87 | Three mapped cases (75, 74 `extra_ca_`, lock slugs); the rest print ocx's own message. |
| duplicate `NAME` error | Gone; a second target of the same `<name>` with another file is refused. |

Verify each row against `git show af62b0d:site/legacy/ocx.cmake` (the 0.4 rst) before the page is written; `site/legacy/` goes away in the same package.

## Examples

`task test:examples` runs every directory below on CMake 3.25.2, 3.31 and 4.4 (the three binaries `task test` already resolves), one scratch `OCX_HOME` under `build/` shared by the examples of a leg, the canary through `-DOCX_EXECUTABLE=` (never `OCX_BOOTSTRAP=ON`: the default download refuses until 0.7.0 is in the snapshot), the gate spelled for the binary (`-Werror=dev`, `-Werror=author` on 4.4). Configure, build and ctest each exit 0. CI runs the legs on ubuntu, macOS and Windows (the examples job of `.github/workflows/basic-repo.yml`, which is off today). `ci:test` calls `test` and `test:examples`. Locks are regenerated with `ocx lock` into a scratch store; a committed lock records the ocx that wrote it, so the examples are re-locked with the stable 0.7.0 at release.

| Directory | Action | Must prove |
|---|---|---|
| `examples/tutorial` | rewrite | The README and tutorial project: `ocx_project(dev)`, `${dev_RUN} jq --version` in a custom target. The build log holds `jq-`. Regions `tools` and `full` stay (the README doc test compares them). |
| `examples/project` | rewrite | Groups (`default`, `lint`); `GROUPS` and `TOOLS`; run form in a custom target, in `add_test` and in a `shellcheck` target; `LAZY_MODE` or `EXEC_OPTIONS` in one call. A project with `[env]` is not needed. |
| `examples/targets` | new | `TARGETS` with `TOOLS jq`: `jq::jq` in `add_custom_command` and `add_test`; a second directory uses the same target. |
| `examples/package` | rewrite | `ocx_package` with `PACKAGES` and no project file; run form; `ROOT` then `find_program(... HINTS ${name}_ROOT)`; remove `index/`. |
| `examples/find_package` | rewrite | `find_package(ocx 0.7 REQUIRED)`, `ocx_SOURCE`, `ocx::ocx` in `add_test`. Found through `OCX_EXECUTABLE` here and through PATH in the cast. |
| `examples/cross_build` | rewrite | A toolchain file with `ocx_package(target PACKAGES ... ROOT PLATFORM linux/arm64)`; `find_library` or `find_package` finds a file of the target platform under the root; find-root modes. The package that carries a library is chosen from the registry catalog (open question O3). |
| `examples/policy` | rewrite | `ocx_policy(ALLOW_UNVERIFIED)`: a test reads `${dev_RUN}` and `ocx_get_run` and finds `OCX_NO_VERIFY=1`; without the call an ambient `OCX_NO_VERIFY` is absent. Drop `ocx-config.toml`. |
| `examples/offline` | new | A preset with `OCX_ARGS` `--offline;--frozen` (schema 6). The task configures and builds once online to warm the store, then again in a fresh build directory with the preset and dead proxies. |
| `examples/toolchain` | new | An unedited `CMakeLists.txt` that calls `find_program(JQ NAMES jq)` and `find_package(Python3 ...)`; `cmake/ocx_preamble.cmake` (three lines); a `CMakePresets.json` (schema 6) listing it in `CMAKE_PROJECT_TOP_LEVEL_INCLUDES`; `ocx.toml` with groups `toolchain` and `deps` (binding `Python3`). A second preset `chained` uses a include file with its own provider and `ocx_provide_dependency`. Proves the unedited file resolves the ocx tools on all three CMake versions. |
| `examples/toolchain_compiler` | new | The compiler recipe in the include file (zig, `CMAKE_C_COMPILER_ARG1 cc`), Ninja on PATH, two `cmake --preset` runs without `--fresh`, then build and run. Skips follow the harness cases `surf_compiler_*`; the CI legs decide any Windows skip. |
| `examples/ci` | rewrite | `github-actions.yml`: three systems, one ocx per runner, cache of `OCX_HOME` keyed by `ocx.lock`, the offline second configure through `OCX_ARGS`. Checked by actionlint in `task lint`. |
| `examples/frozen_index` | delete | The index snapshot is gone with `ocx_index`. |

Each CMake example keeps `cmake_minimum_required(VERSION 3.25...4.4)`, regions the pages cite, and the SPDX header. None says canary.

## Casts

Ten recordings exist; each is a real run, never typed output. A cast script is also a ctest (`doc/<key>`, label `docs`, not on Windows). The wrapper `site/scripts/run-cast-script.sh` runs in an empty world with no ocx on PATH and `CAST_OCX` set; it must now hand the script the canary as `CAST_OCX` (replacing the host ocx, which is 0.6.x and refused) and must not export `OCX_EXECUTABLE` unless a cast needs it. A script puts `dirname $CAST_OCX` on PATH in its silent setup when it shows PATH discovery. The old `CAST_OCX_EXECUTABLE` knob stays for casts that show an explicit path.

| Script today | Action | New key and what it shows |
|---|---|---|
| `tutorial__first-configure.sh` | rescript | `tutorial/first-configure`: `ocx lock`, configure, build; jq pulled at the first build use. |
| `guides-add-a-tool__stale-lock.sh` | rescript | `guides-add-a-tool/stale-lock`: add a tool, configure refuses with the lock fix, `ocx lock`, configure passes. |
| `guides-add-a-tool__bins-typo.sh` | rescript | `guides-add-a-tool/tool-typo`: `TOOLS jqq` refused with the known bindings listed, then fixed. File renamed. |
| `guides-add-a-tool__bootstrapped-lock.sh` | record at release | `guides-get-ocx/bootstrapped-lock`: no ocx on PATH, download, then `ocx lock` with the downloaded binary. Needs the real 0.7.0 download. |
| `guides-cross-build__foreign-paths.sh` | drop | `PLATFORM` exports are gone. |
| `guides-find-package__find-program.sh` | rescript | `guides-find-package/find-program`: `ocx_package(... ROOT)`, `find_program` misses without `HINTS`, hits with them. |
| `guides-mirror__bootstrap.sh` | record at release | `guides-download-ocx/mirror`: loopback mirror built by `site/scripts/make-cast-mirror.py` from the embedded snapshot's pinned row, first configure refused, then through `OCX_INSTALL_MIRROR_URL`. Works once the pin is 0.7.0. |
| `guides-pin-and-freeze__floating-fatal.sh` | drop | The floating-tag error is gone. |
| `guides-pin-and-freeze__frozen-offline.sh` | rescript | `guides-offline-and-frozen/frozen-offline`: `OCX_ARGS` offline configure and build on a warm store; verification repeats with dead proxies. Measure `--frozen` on the canary first and keep only what passes. |
| `guides-use-system-ocx__find-package-ocx.sh` | rescript | `guides-get-ocx/find-package-ocx`: `find_package(ocx)` not found with nothing installed, found with ocx on PATH (`ocx_SOURCE` path). The download step is shown as a code block until it can be recorded. |
| (new) | new | `guides-cross-build/target-root`: configure a toolchain project and list the target-platform root. |
| (new) | new | `guides-toolchain-include/preset`: `cmake --preset dev` with an unedited `CMakeLists.txt` finds the ocx `jq`. |

A record-at-release script is written now with the header `# cast: at-release`. The recorder and the ctest registration skip every script whose header is not `# cast: true`; the page shows the cast region as a snippet (`site/casts/<script>.sh#cast`) and carries no `<!-- cast: -->` directive until the release flips the header. `check-anchors.mjs` requires every cast directive to embed a recorded cast.

## Deletions

| Path | Why |
|---|---|
| `site/legacy/` (both files) | Reference now generates from `ocx.cmake` and `Findocx.cmake`. Delete after the migration page is written (the 0.4 rst stays in git history). |
| `examples/frozen_index/` | Index snapshots are gone. |
| `examples/package/index/` | Same. |
| `examples/policy/ocx-config.toml` | `CONFIG` is gone. |
| `site/pages/guides/pin-and-freeze.md`, `pin-digests.md`, `mirror.md`, `mirror-packages.md`, `policy-and-config.md`, `migrate-04.md` | Replaced by `offline-and-frozen`, `download-ocx`, `policy`, `migrate-1-0`. |
| `site/pages/concepts/reproducible-first.md` | Replaced by `trust.md`. |
| `site/pages/troubleshooting/module-conflicts.md` | The duplicate-`NAME` half is gone; the second-copy half moves to `configure-errors`. |
| `site/pages/reference/commands/ocx_index.md` | Command removed. |
| `site/casts/guides-pin-and-freeze__floating-fatal.sh` and its fixture dir | Concept gone. |
| `site/casts/guides-cross-build__foreign-paths.sh` and its fixture dir | Replaced by `target-root`. |
| `tests/fixtures/floating_fatal.cmake`, `tests/fixtures/stale_lock/` | Embedded by `configure-errors`; 0.6 fixtures. The `stale_lock` harness case stays. |
| `tests/reconfigure_check.cmake` | Reconfigure memo is gone; `lazy-vs-eager` embedded it. |
| `tests/helpers.cmake` lines 190 to 193 (region `nested-opt-out`) | Kept only for the page that embeds it. |
| `.agents/research/docs-use-cases.md` | 0.6 survey of alternatives; superseded. |

Not deleted: `site/scripts/make-cast-mirror.py` (reused at release), `.agents/research/casts-pipeline.md`, `docs/discovery/*` (evidence, marked stale above), `CHANGELOG.md`.

Code and tests that follow the removals (found by grep for `ocx_index`, `OCX_ALLOW_FLOATING`, `OCX_PULL`, `floating`, `legacy`):

- `site/scripts/port-docs.mjs`: `LEGACY` becomes empty, `EDIT_URLS` point at `ocx.cmake` and `Findocx.cmake`, the `ALIASES` entry `OCX_<NAME>_RUN` goes.
- `site/scripts/check-anchors.mjs`: read `ocx.cmake`, not `site/legacy/ocx.cmake`; the Findocx page ids.
- `site/scripts/port-docs.test.mjs` (expected command list and the `ocx_index` expansion) and `site/scripts/rst.test.mjs` (uses `ocx_index` as a fixture name): follow the new command list; rename the fixture name so a grep for removed names stays clean.
- `site/scripts/stubs.mjs`: unchanged.
- `README.md`, `CONTRIBUTING.md`: rewritten as above.
- `site/pages/**`: every `snippet:` and `cast:` directive cites a file that exists (a stale one fails `port-docs`).

## Findings in the code that the docs must not hide

These are read from `ocx.cmake`, not run.

1. Removed names that are not refused: the variables `OCX_INDEX`, `OCX_FROZEN`, `OCX_DEFAULT_PLATFORM`, `OCX_PROJECT_FILE` and the result lists `OCX_<NAME>_RUN`, `_RUN_<BIN>`, `_PATHS`, `_ENV_*`, `_CONTENT` are no longer set or read, so `${OCX_TOOLS_RUN} jq` expands to the bare tool name and runs a host `jq` or fails at build time. The design says each removed name refuses with its replacement. Report to the module owner; until fixed the migration page says "silent".
2. `ocx_project(NAME TOOLS BINS jq)` is accepted as a project named `NAME` with tools `BINS` and `jq`; it fails on an unknown tool `BINS`, which does not point at the migration page. `ocx_package(NAME ...)` fails with "expected exactly one name". Same remedy.
3. `OCX_BOOTSTRAP=ALWAYS` and a `file://` URL refuse with the generic messages ("neither ON nor OFF", "not an https URL"), not with a replacement.
4. The variables reference lacks entries for `OCX_BINARY_PIN`, `OCX_NO_CONSENT`, `OCX_NO_UPDATE_CHECK`, `OCX_SELF_UPDATE`, `OCX_NO_CONFIG_REFRESH` and `OCX_EXTRA_CA_CERTS`. Each is read by the code (a CMake variable replaces a default, an empty one drops it). Add `.. variable::` entries to the rst block, from the prose already there.
5. `__OCX_MODULE_VERSION` is still `0.4.0` and `__OCX_PIN_VERSION` `0.6.6`. Both move at the release (stamp by `release:bump-files`, pin by `task dist:update`); a doc never prints either.
6. `ocx_get_run` reads the global property: two directories calling one `<name>` share it, the variable `<name>_RUN` stays per directory. The `run-tools` page says so.
7. `README.md` and `CONTRIBUTING.md` still describe the 0.4 module.

## Tooling the next agents need

- Page sources are Markdown in `site/pages`; `site/scripts/port-docs.mjs` expands `<!-- snippet: <path>[#region] -->`, `<!-- cast: <key> -->` and `<!-- cmake: ... -->` into `site/src/content/docs` (ignored by git). Command pages are one stub each.
- Doc tests that were switched off and must return: a README check (the quick-start fences equal the `tutorial` regions, script mode, registered as `doc/readme/quick-start`) and the cast registration (`doc/<key>` per script with `# cast: true`). Both live in `tests/*.cmake` and are registered from `tests/helpers.cmake` called by `CMakeLists.txt`. They exist in git history at `256ce21^:tests/readme_check.cmake` and `256ce21^:tests/casts.cmake`. The other agent edits `tests/harness.py`, `tests/run.py` and `tests/cases_*.py`; the docs package touches only the `tests/*.cmake` files, `CMakeLists.txt` and the region in `helpers.cmake`.
- Claims on pages are backed by harness cases where they exist: `cold_first_use`, `cold_lazy_mode`, `stale_lock`, `missing_lock`, `unknown_group`, `unknown_tool`, `lock_three_configures`, `command_not_found_65`, `offline_warm`, `offline_cold_fails`, `root_python3`, `root_dir_dropped`, `root_deferred_refused`, `targets_*`, `verify_dropped`, `verify_allowed`, `yanked_allowed`, `error_75_no_retry`, `error_lock_slugs`, `removed_*`, `defaults_environment`, `prefix_*`. A page that states behaviour with no case here gets one added through the other agent, or the sentence goes.
- Every command in `task site:check` runs under `ocx exec -- task`. `task site:install` first. `task site:casts` needs asciinema (group `docs`), `cmake`, `ninja` and network, and the canary through `CAST_OCX`.
- Local gates that may fail for outside reasons: lychee in `task lint` (the certificate of ocx.sh) and Lighthouse (no Chromium).

## Open questions

- **O1 (decided here).** A first lock needs an ocx CLI, because the module never writes a lock. The tutorial's precondition names ocx 0.7.0 on PATH. A machine with no ocx writes its first lock with a downloaded ocx (`get-ocx`, cast at release).
- **O2.** The Windows spelling of the example commands, the `.exe` shims and the PATH key spelling are measured only by the three-system CI run. Pages state what the CI shows, no more.
- **O3.** `examples/cross_build` needs a package from the registry that carries a library for a foreign platform. None is named in the repository; the writing agent checks the catalog and reports the choice.
- **O4.** What replaces `ocx_policy(SIGSTORE_TRUSTED_ROOT)` in ocx 0.7.0 is ocx's own documentation, not this module's; the migration row says "refused" and links no replacement until confirmed.
- **O5.** A `--frozen` root flag with `exec`, `status` and `env` is passed through by the module and validated by ocx; the offline page quotes only the combinations a cast or a case has run.

## Deviations from this plan

Recorded when the pages were written, so the plan and the pages agree.

- `guides/use-system-ocx.md` is deleted and its content lives in `guides/get-ocx.md`. The recording key moved from `guides-use-system-ocx/find-package-ocx` to `guides-get-ocx/find-package-ocx`.
- `troubleshooting/` pages hold at most four entries each (DOC-TYPE-09), so each entry is a family of messages with a table of the exact text, its cause and its fix. Anchors: `finding-ocx`, `lock-and-project`, `packages-and-targets`, `include-file` (which also holds the second-copy refusal) on the configure page, and `urls-and-manifests`, `below-floor`, `transfer`, `archive` on the download page.
- The record-at-release scripts `guides-get-ocx/bootstrapped-lock` and `guides-download-ocx/mirror` exist with the header `# cast: at-release`. Their pages show hand-typed `-norun` blocks, and nothing records them until the default download works.
- The site keeps no redirects for the deleted addresses, so they return 404.
- The cast fixtures of the removed pages are deleted. Scripts that need a project copy it from `examples/`.
