# ocx 0.7 contract and CMake floor (what `ocx.cmake` depends on)

Measured on 2026-12-19 on Linux x86_64 (stock Ubuntu kernel 6.8, not WSL: no Windows host was reachable; glibc, gcc 13.3, no clang). This file replaces the research record for ocx 0.6.
It is the evidence behind the design of the rewrite for ocx 0.7.0 only. Where this file and documentation disagree, this file wins.

## What was measured, and on what

| Subject | Version | Notes |
|---|---|---|
| ocx (bound) | `0.7.0-canary+20261215193821`, channel `dev`, commit `412e9c5c`, target `x86_64-unknown-linux-musl`, `schema_version` 2 | The canary. No ocx 0.7.0 release existed on this date. |
| ocx (refused) | `0.6.8`, channel `release`, commit `720f08a6`, `schema_version` 1 | The predecessor the module must refuse. |
| CMake | 3.25.2 (the floor), 3.31.12, 4.4.6 | 3.25.2 came from the PyPI wheel, 3.31.12 and 4.4.6 from the packages `ocx.sh/kitware/cmake:3.31` and `:4.4`. |
| Generators | Ninja 1.13.2, Unix Makefiles | MSBuild and Xcode were not run. |

How to get the same ocx binary. The canary is the package `ocx.sh/ocx/cli:0.7.0-canary_20261215193821` (the tag spells `+` as `_`). Its linux/amd64 digest starts `sha256:49509346b000` and ends `7174`. Pull it into a scratch store and copy the binary out:

```
$ env -u __OCX_ENV_STATE OCX_HOME=$OCX_HOME $OCX_OUTER --format json package pull ocx.sh/ocx/cli:0.7.0-canary_20261215193821
$ cp $OCX_HOME/packages/ocx.sh/sha256/49/509346b0003d6563a259325296f17d/content/bin/ocx $OCX
$ sha256sum $OCX
1c58cede72be0f6e6a17e55af8f87ef1a0022547f3fc6340cd5c93dfd0530d15  $OCX
```

The 0.6.8 binary was copied from an installed 0.6.8 store; its sha256 is `fae9e4a8e4a43fa03c3408195130865b1e9640c58a00c666389f4217aaffe142`. The pulls were unsigned (no trust policy covers `ocx.sh/ocx/cli` or `ocx.sh/kitware/cmake`).

Conventions in this file.

- `$OCX` is the canary, `$OCX_PREV` is 0.6.8, `$OCX_HOME` is an empty scratch store, `$PROJECT` is a directory holding an `ocx.toml` and its `ocx.lock`, `$CMAKE` is one of the three CMake binaries, `$S` is a scratch directory.
- Every ocx command ran as `env -u __OCX_ENV_STATE OCX_HOME=$OCX_HOME $OCX ...`, written below as `$OCX ...` for short. The interactive shell of the measuring host exports `__OCX_ENV_STATE`; an outer ocx on `PATH` then forces the global tier and fails under a scratch store. Never run an ocx binary against a scratch task without an explicit scratch `OCX_HOME`.
- The default `$PROJECT` has two groups. Group `default` binds `ninja` = `ocx.sh/ninja-build/ninja:latest` (1.13.2) and `task` = `ocx.sh/go-task/task:latest`. Group `extra` binds `actionlint` and `lychee`. The lock was made by the canary with `$OCX lock`.
- Each fact ends with a check label.
  - **confirmed**: a second agent re-ran the measurement and got the same result.
  - **not re-checked**: only the first agent measured it. The statement stands as a single source.
  - **refuted, corrected**: the second agent got a different value. The corrected value is given.
- A fact the evidence does not support is not in this file. The last section lists what is open.
- One slip is worth knowing. A spike ran an ocx shim without `OCX_HOME` and it used the default store of the user. Every shim and launcher command below therefore sets `OCX_HOME`.

Contents: 1 handshake and contract numbers; 2 error documents and exit codes; 3 project file and lock; 4 `status`; 5 `env` and `package env`; 6 `exec` and `package exec`; 7 lazy mode and shims; 8 platforms; 9 environment variables; 10 release archive; 11 CMake `find_program`; 12 archives; 13 `file(RENAME)` and `file(LOCK)`; 14 `file(DOWNLOAD)`; 15 `cmake -E env`; 16 `execute_process`; 17 `string(JSON)`; 18 `find_package_handle_standard_args`; 19 top-level include; 20 dependency provider; 21 imported executables; 22 Not measured.

## 1. Handshake and contract numbers

**1.1 The handshake is `--format json version`.** It exits 0 and prints the schema version, the version string and a `contract` object.

```
$ $OCX --format json version
exit 0
  "version": "0.7.0-canary+20261215193821",
```

Confirmed.

**1.2 Contract numbers of the canary.** `contract.errors` is 2. The commands the module uses are `version` 1, `status` 1, `env` 2, `exec` 2, `package env` 2, `package exec` 2. The reports are `VersionData` 2, `StatusReport` 2, `EnvVars` 2. `lock`, `pull` and `package install` are 2, `inspect` is 1. The top-level `schema_version` is 2.

```
$ $OCX --format json version
exit 0
    "errors": 2,
```

Confirmed (the second agent re-read every number named here).

**1.3 Contract numbers of 0.6.8.** `schema_version` is 1 and `contract.errors` is 1. The same commands are all at 1: `env` 1, `exec` 1, `package env` 1, `package exec` 1, `status` 1, `version` 1; `EnvVars`, `StatusReport` and `VersionData` are 1. So 0.6.8 is refused by the contract numbers: `errors` 1 is below 2 and `env` 1 is below 2.

```
$ $OCX_PREV --format json version
exit 0
  "schema_version": 1,
```

Single source (the output captured while building the scratch binaries). **This corrects the plan, which says 0.6.8 answers without a `contract` object.** It answers with one; only the numbers are lower. The module may not treat a missing `contract` as the refusal test.

**1.4 The canary tolerates what an outer 0.6.8 exports.** See 9.2.

## 2. Error documents and exit codes

**2.1 Missing lock.** `env` and `exec` both exit 78. The error document is on stdout and the human line `error: ...` is on stderr, so both streams carry it. `kind` is `config_error`, `detail` is `lock_missing`, `retryable` is false, `context` is `{}`. The `message` repeats its own sentence twice, separated by `: `. The module must branch on the exit code and `detail`, never on `message`.

```
$ $OCX --format json --project $PROJECT env          # no ocx.lock
exit 78
{"schema_version":2,"command":"env","exit_code":78,"error":{"kind":"config_error","detail":"lock_missing",...
```

stdout 458 bytes, stderr 264 bytes. Confirmed.

**2.2 Stale lock.** `ocx.toml` edited after the lock was made. `env` and `exec` exit 65, `kind` `data_error`, `detail` `lock_stale`. The document has the same envelope as 2.1.

```
$ $OCX --format json --project $PROJECT env          # ocx.toml newer than ocx.lock
exit 65
..."kind":"data_error","detail":"lock_stale"...
```

stdout 324 bytes, stderr 134 bytes. Confirmed.

**2.3 Unknown group.** `env -g nope` exits 64, `kind` `usage_error`, `detail` `usage`, message `unknown group 'nope' in --group filter`. The error line also goes to stderr in JSON mode.

```
$ $OCX --format json --project $PROJECT env -g nope
exit 64
```

Confirmed.

**2.4 Missing project file.** `--project` naming a file that does not exist exits 79, `kind` `not_found`, `detail` `config_file_not_found`.

```
$ $OCX --format json --project $S/missing/ocx.toml status
exit 79
```

Confirmed.

**2.5 A command that resolves nowhere.** `exec` of a name that is in no composed directory and not on the inherited `PATH` exits 65. The JSON document is on stdout and the `error:` line also on stderr. The message embeds the whole searched `PATH`, about 2 KB.

```
$ $OCX --format json --project $PROJECT exec -- no-such-tool-xyz --version      # a name on no PATH; `cmake` also gives 65 only on a host without cmake
exit 65
..."exit_code":65,"error":{"kind":"data_error","detail":"command_not_found",...
```

Confirmed (the second agent got the same `kind` and `detail`).

**2.6 Usage errors.** `exec` with no argument list exits 64; `exec --bogus` exits 64; an unknown `-p` platform string exits 64 and lists `darwin, linux, windows, wasip1, wasip2`. Whether a clap usage error carries a JSON envelope in 0.7 was not captured. Single source.

**2.7 Exit codes seen, as a table.**

| Code | Where it was seen |
|---|---|
| 0 | success; `status` always |
| 64 | usage error, unknown group, `package exec --no-consent`, flag `--lazy-mode ALWAYS` |
| 65 | stale lock, command does not resolve, a shim run with 0.6.8 as `ocx` on `PATH` (the error is 0.6.8's own, the shim does no version check; see 7.5) |
| 74 | the compiler shim could not start the ocx named in its launch record |
| 78 | missing lock, bad `OCX_LAZY_MODE`, no ocx for a shim, `-p linux/arm64` without libc |
| 79 | missing project file, `--offline` on a cold store, unknown package id |
| 1, 2, 7, 137 | forwarded unchanged from the child (see 6.3) |

The codes 64, 65, 78 and 79 collide with exit codes of tools run under `exec`. A caller cannot tell an ocx failure from a tool failure by the number alone. Single source for the table as a whole; each row is confirmed where its own fact says so.

## 3. Project file and lock

**3.1 `--project` takes a directory or a file.** The output for the directory is byte-identical to the output for `ocx.toml` in it.

```
$ $OCX --format json --project $PROJECT env > a.json; $OCX --format json --project $PROJECT/ocx.toml env > b.json; cmp a.json b.json
exit 0
```

The file was 587 bytes in the first run and 593 in the second. Confirmed.

**3.2 Any file name is accepted, the lock is always `ocx.lock` beside it.** A project file called `tools.toml` works, but the lock is read from `ocx.lock` in the same directory and `tools.lock` is ignored.

```
$ $OCX --format json --project $S/t/tools.toml env       # only tools.lock present
exit 78
..."detail":"lock_missing"...ocx.lock...
```

After copying the lock to `$S/t/ocx.lock` the command exits 0. Confirmed.

**3.3 `ocx lock` installs on a new lock.** `$OCX lock` on a project without a lock exits 0, prints progress and an unsigned-index warning on stderr, and a JSON `{schema_version, items[{name, group, digest, platform_digests}]}` on stdout. The lock file has `lock_version` 4 and `generated_by` `ocx 0.7.0`. The command also pulled the four packages into the store on a new lock (the first run and its repeat on two cold stores; the per-run count is not recorded). A re-lock of an unchanged lock prints nothing and installs nothing. One project of six packages installed nothing and this was not explained. The module never calls `lock`. Single source; the install behaviour is observed, not explained.

## 4. `status`

**4.1 Shape.** `status` exits 0 and reports `{schema_version:2, project, lock:{present, current, lock_version, declaration_hash, declaration_hash_expected, generated_by, generated_at}, groups:{<name>:{tools:{<binding>:{declared, platform_digests}}, env:{}}}, package_settings:{}}`. `platform_digests` had six keys, among them `linux/amd64+libc.glibc`.

```
$ $OCX --format json --project $PROJECT/ocx.toml status
exit 0
  "current": "current",
```

Confirmed.

**4.2 `status` always exits 0 and `lock.current` is the probe.** The values are `current`, `stale` and `no_lock`.

- No lock: `lock = {present:false, current:"no_lock", declaration_hash_expected}`; tools carry only `declared`.
- Stale lock: `current` is `stale`, `declaration_hash` differs from `declaration_hash_expected`, and `declared` shows the new text.
- Corrupt lock: `present` is true, `message` is `<path>/ocx.lock: invalid TOML`, `current` is `no_lock`.
- Missing project file: exit 79 (2.4).

```
$ $OCX --format json --project $PROJECT/ocx.toml status      # three variants of the lock
exit 0
```

Confirmed.

**4.3 `status` has no group flag.** `status -g extra` exits 64, `kind` `usage_error`, `detail` `invalid_command_line`, message `unexpected argument '-g' found`. The help says there is no `-g` and no NAME. `--offline` is accepted and inert. The module must read the groups from the JSON itself, and an unknown group shows as a missing key under `groups`.

```
$ $OCX --format json --project $PROJECT/ocx.toml status -g extra
exit 64
```

Confirmed.

**4.4 `status` needs no network and writes nothing into the project.** `strace -f -e trace=connect` on `status` against a fresh store showed 0 `connect(` lines and exit 0. A positive control, `env` against a cold store, showed 23. `OCX_OFFLINE=1` with a dead `HTTPS_PROXY` also exits 0. A listing of the project directory (path, size, mtime) was identical before and after. The only write is in a fresh store: `$OCX_HOME/state/host/capabilities.json` (a libc loader probe, TTL 86400 s). `version` writes nothing in a fresh store.

```
$ /usr/bin/strace -f -e trace=connect $OCX --format json --project $PROJECT/ocx.toml status 2>&1 | grep -c 'connect('
0
```

Confirmed. A network namespace block (`unshare -rn`) was not available on the host (see 22).

## 5. `env` and `package env`

**5.1 Report shape.** `env --format json` prints `{schema_version:2, items, binaries, entrypoints, integrations, advisories}`. `items[]` keys seen: `key`, `value`, `kind`, and `package` only on rows tied to a package. No row carried `separator` or `source`. `kind` was `path` for `PATH` rows and `constant` for `JAVA_HOME`. `binaries[]` and `entrypoints[]` are `{name, package}`. `integrations` and `advisories` were empty in every run, so the element shape of `advisories` is unknown and must be read tolerantly.

```
$ $OCX --format json --project $PROJECT/ocx.toml env
exit 0
{"schema_version":2,"items":[{"key":"PATH","value":"...","kind":"path","package":"..."}...
```

Confirmed (item keys `key`, `kind`, `package`, `value` and `schema_version` 2).

**5.2 The `package` value is the toml identifier plus the locked digest.** It is the identifier as written in `ocx.toml`, registry-qualified, tag kept, then `@` and the locked digest of the host platform (or of `-p`). Example: `ocx.sh/ninja-build/ninja:latest@sha256:e2ce13...`. The binding name (`ninja`, `task`) appears nowhere in `items`, `binaries` or `entrypoints`. `binaries[].name` is the executable name (`java`, `npm`), not the binding. The binding is only in the path segment `links/<group>/<binding>/`. A caller maps a row to a binding by that path segment or by the identifier before the `@`.

```
$ $OCX --format json --project $PROJECT/ocx.toml env
exit 0
"package":"ocx.sh/ninja-build/ninja:latest@sha256:e2ce13..."
```

Confirmed.

**5.3 `env` rows are project links, not store paths.** The value is `<project>/.ocx/toolchain/links/<group>/<binding>/content[/bin]`, a symlink into the store. The ending varies. `env` link rows were seen for ninja and task (`content`) and pipx (`launchers/<16hex>`). The other endings come from the `package env` store rows of 5.10: `content/bin` (node, python, JDK, protoc) and `content` (zig). `package env` returns store paths `<home>/packages/ocx.sh/sha256/<xx>/<rest>/content[/bin]`.

```
$ $OCX --format json --project $PROJECT/ocx.toml env
exit 0
"value":"$PROJECT/.ocx/toolchain/links/default/ninja/content"
```

Single source for the census of seven packages (node, python, JDK, zig, protoc, pipx, ninja); the second agent could not re-check it. Confirmed for ninja.

**5.4 One `PATH` row held one directory in everything seen.** No row held a path separator across seven packages. A row with several directories was not observed. The module must still not assume one directory. Single source.

**5.5 Order and groups.** Rows come in declared order within a group, groups in `-g` order. Without `-g` only `default` is selected. `-g default -g extra` returns four rows and four binaries. `env -g extra` on a cold store installs only the packages of `extra` (actionlint, lychee) and the rows point at `links/extra/<binding>/content`.

```
$ $OCX --format json --project $PROJECT/ocx.toml env -g extra
exit 0
```

The first claim (selection and order) is confirmed; the install-only-`extra` result was not re-run (not re-checked).

**5.6 `env` installs.** Plain `env` on a cold store installs every package of the selected groups, prints pull lines on stderr and JSON only on stdout, and exits 0.

```
$ $OCX --format json --project $PROJECT/ocx.toml env      # cold $OCX_HOME
exit 0
```

Confirmed (packages for `ninja` and `task` both present afterwards).

**5.7 `env` writes into the project directory.** `env` creates `$PROJECT/.ocx/toolchain/{active, .gitignore, links/<group>/<binding>, shells/...}` (`add` of a toolchain package also renders a shim under `shells/default-<hash>/bin/`). `status` creates nothing there. Inference, not run: a read-only checkout cannot run `env`; whether `exec` writes there was not isolated.

```
$ $OCX --format json --project $PROJECT/ocx.toml env; ls $PROJECT/.ocx/toolchain
exit 0
```

Confirmed.

**5.8 `env --no-pull` installs nothing and returns nothing for a cold store.** It exits 0 with empty `items` and `binaries` and one stderr warning per tool: ``warning: ninja not installed; run `ocx pull` to fetch or drop --no-pull``. Absent packages are omitted, not listed as dangling. It still creates `$PROJECT/.ocx/toolchain`.

```
$ $OCX --format json --project $PROJECT/ocx.toml env --no-pull      # cold $OCX_HOME
exit 0
```

Confirmed.

**5.9 `package env <id>` installs and returns store paths.** On a cold store `package env ocx.sh/ninja-build/ninja:latest` exits 0, pulls the package, and returns one row `{key:PATH, value:<home>/packages/ocx.sh/sha256/e2/ce13.../content, kind:path, package:"...:latest@sha256:e2ce..."}`. Two ids give the rows concatenated in the order given. An unknown id exits 79 with `is not in the index`.

```
$ $OCX --format json package env ocx.sh/ninja-build/ninja:latest
exit 0
```

Mostly confirmed (the unknown-id exit 79 and the lazy form were re-run; the single-package row was not).

**5.10 Rows of six real packages.** Layouts under `<pkg>/content`:

| Package | Rows | Notes |
|---|---|---|
| temurin (JDK) | `PATH` `<pkg>/content/bin`; `JAVA_HOME` `<pkg>/content` (kind `constant`) | layout bin conf include legal lib man |
| python-build-standalone | `PATH` `<pkg>/content/bin` | has `lib/pkgconfig/python3*.pc`, no `lib/cmake` |
| node | `PATH` `<pkg>/content/bin` | no cmake directory |
| zig | `PATH` `<pkg>/content` | no `bin`; the binary is at `content/zig` |
| protoc | `PATH` `<pkg>/content/bin` | no `lib` at all |
| pipx | `PATH` `<pkg>/launchers/<16hex>` | not under `content`; declares an entry point |

The rule "prefix is the parent of a `PATH` row ending in `bin`" is a heuristic: zig and pipx have no `bin`. Not re-checked.

**5.11 No package exports `CMAKE_PREFIX_PATH`.** The `env` keys in the `metadata.json` of 159 packages across three stores (two scratch stores and one existing local store) were `PATH` 159, `SDKGEN_CORPUS` 7, `JAVA_HOME` 6, `OPENCODE_DISABLE_AUTOUPDATE` 1 (the first agent also saw `PYTHONPATH` and `PYTHONDONTWRITEBYTECODE`). Only the packages pulled were searched, not the whole catalog.

```
$ grep -l CMAKE_PREFIX_PATH $OCX_HOME/packages/*/sha256/*/*/metadata.json
exit 1
```

Confirmed.

**5.12 No package found ships a CMake package config.** In five content trees `lib/cmake` and `share/cmake` are absent and a `find` for `*Config.cmake`, `*-config.cmake`, `*Targets.cmake` returns nothing. With CMake 3.31, `-DCMAKE_PREFIX_PATH=<python content>` found `Python3` (Interpreter and Development, 3.14.11) through CMake's own Find module. `JNI` was not found from the JDK prefix and was found with `JAVA_HOME` set. Not re-checked.

## 6. `exec` and `package exec`

**6.1 First use installs on the spot.** `exec -- ninja --version` on a cold store exits 0 with stdout exactly `1.13.2`. stderr carries six progress lines (`Package ... not found locally, pulling.`, `no trust policy covers ...`, `Downloading layer ...`). `-q` and `OCX_QUIET=1` do not silence them, so a CMake log keeps them. In eager mode the whole selected group installs (ninja and task), not only the tool that runs. A warm run prints nothing on stderr.

```
$ $OCX --project $PROJECT/ocx.toml exec -- ninja --version      # cold $OCX_HOME
exit 0
1.13.2
```

Confirmed (rc 0, stdout `1.13.2`, six stderr lines, both packages installed).

**6.2 `--offline` on a cold store exits 79; `--frozen` on a cold store exits 0.** Confirmed.

```
$ $OCX --project $PROJECT/ocx.toml exec --offline -- ninja --version      # cold $OCX_HOME
exit 79
```

**6.3 The child's exit code is forwarded unchanged.** `task --nonsuch` gives 2, `ninja -C /nonexistent_dir` gives 1, `sh -c 'exit 7'` gives 7, a child killed by SIGKILL gives 137.

```
$ $OCX --project $PROJECT/ocx.toml exec -- sh -c 'exit 7'
exit 7
```

Confirmed.

**6.4 The composed environment is prepended to the inherited `PATH`.** So `sh` and other host tools still resolve under `exec`. Exit 65 (2.5) happens only for names missing from the whole `PATH`. A module that wants "this tool must come from the package" cannot rely on exit 65. Single source for the `sh` case; the 65 case is confirmed.

**6.5 `exec -g extra`.** `exec -g extra -- lychee --version` prints `lychee 0.24.2`, installs the whole group (actionlint too) and `exec -g extra -- ninja --version` exits 65 because ninja is not in the selected group. The first part was not re-run (not re-checked); the exit 65 was confirmed.

**6.6 Warm cost per call.** Over 100 runs each, output to /dev/null, no failures in any run.

| Run | direct store binary | `exec -- ninja --version` | `package exec <id> -- ninja --version` |
|---|---|---|---|
| first agent | 2.21 ms | 15.33 ms | 14.23 ms |
| second agent | 3.2 ms | 24.2 ms | 27.1 ms |

**Refuted, corrected.** The first agent's overhead of 12 to 13 ms did not reproduce. On a noisier host the overhead was 21 to 24 ms, and `package exec` was not faster than `exec`. The module should plan for 10 to 25 ms per wrapped call, and the figure depends on host load.

```
$ time (for i in $(seq 100); do $OCX --project $PROJECT/ocx.toml exec -- ninja --version >/dev/null; done)
```

**6.7 Parallel first use is safe.** Eight parallel cold `exec -- ninja --version` against one store, four trials, plus a run with `OCX_JOBS=1`, plus eight `package exec`: all processes exited 0 with `1.13.2` and exactly one download per package happened (two `Downloading layer` lines in total, one for ninja and one for task). Every process printed `not found locally, pulling` but only one downloaded. No lock, timeout or corruption text appeared. After the run `temp/` held two stray directories. The CMake side needs no lock around a first use.

```
$ for i in 1 2 3 4 5 6 7 8; do $OCX --project $PROJECT/ocx.toml exec -- ninja --version & done; wait
exit 0 (each)
```

Confirmed for three trials of eight with the outputs. The per-process exit codes were not captured in the second run.

**6.8 No lock-wait variable exists.** The environment reference lists no lock or wait variable. The nearest are `OCX_JOBS` (`--jobs`, limits parallel root-package pulls) and `OCX_OFFLINE`. `ocx --help` shows no lock, wait or timeout flag. No lock-wait path was triggered. Not re-checked.

**6.9 `package exec` rejects `--no-consent`; `OCX_NO_CONSENT=1` works for both.** Accepted values are `1, y, yes, true, 0, n, no, false`; `banana` is an invalid-value error. Plain `exec` writes `$OCX_HOME/state/projects/<hash>/consent.json`; with `--no-consent` or `OCX_NO_CONSENT=1` only `state/host/capabilities.json` is written. `exec` also accepts `--consent`.

```
$ $OCX package exec --no-consent ocx.sh/ninja-build/ninja:latest -- ninja --version
exit 64
error: unexpected argument '--no-consent' found
```

Confirmed.

**6.10 Entry points need no special case in `exec`.** `ocx.sh/pypa/pipx:latest` declares `entrypoints:[{name:pipx}]` and no `binaries`. `env` lists it in `entrypoints[]` as `{name, package}` with `binaries` empty and its `PATH` row is `.../links/default/pipx/launchers/<16hex>`. `exec -- pipx --version` exits 0 with `1.21.8`; `exec -- pipx --bogus-flag` forwards exit 2. A rule "the command must be in `binaries`" must also consult `entrypoints[]`. Not re-checked; none of the other ~140 packages in the stores declared an entry point.

## 7. Lazy mode and shims

**7.1 Three ways to ask for lazy mode, same result.** `lazy-mode = "always"` in `ocx.toml`, `OCX_LAZY_MODE=always`, and `--lazy-mode always` give the same four `env` items, the same `binaries`, empty `advisories` and install nothing (no `packages/` directory appears). The lock needs no re-lock for `lazy-mode` (`status` says `current`). `OCX_LAZY_MODE` is case-insensitive (`ALWAYS` exits 0); `OCX_LAZY_MODE=bogus` exits 78 with `invalid value; accepted: never, always`; the flag is case-sensitive (`--lazy-mode ALWAYS` exits 64). `exec --lazy-mode never` forces eager.

```
$ OCX_LAZY_MODE=always $OCX --format json --project $PROJECT/ocx.toml env      # cold $OCX_HOME
exit 0
```

Confirmed.

**7.2 A lazy `env` yields two `PATH` rows per package.** The first is the shim directory `<home>/deferred/<16hex>/ocx.sh/<repo>/sha256/<xx>/<rest>/l` with no `package` key. The second is the project link `.../links/default/<binding>/content` with a `package` key, and that link dangles while the package is deferred. A consumer must accept rows without `package`. Confirmed (four `PATH` rows for two packages: two shim-directory rows without `package`, two project-link rows with it).

**7.3 Lazy `exec` installs only what runs.** `exec -- ninja --version` under lazy mode on a cold store exits 0 with `1.13.2` and installs ninja only (task stays out). Eager mode installs the whole group (6.1). Confirmed.

**7.4 A shim is a native launcher, not a copy of ocx.** `l/ninja` is an ELF file (574,872 bytes, 561 KiB; both agents saw the same size) and `l/ninja.launch` is `{"type":"deferred","schema_version":1,"pinned_identifier":"ocx.sh/ninja-build/ninja:latest@sha256:e2ce..."}`. Confirmed.

**7.5 What a shim needs when a build tool runs it.** Running a shim directly:

| Environment | Result |
|---|---|
| ocx on `PATH` and `OCX_HOME` set | exit 0, installs on the spot |
| `OCX_BINARY_PIN` absolute and `OCX_HOME` set | exit 0, installs on the spot |
| neither pin nor ocx on `PATH` | exit 78, `ocx-shim: no ocx found on PATH; set OCX_BINARY_PIN to an absolute path of ocx or put ocx on PATH` |
| relative `OCX_BINARY_PIN` | exit 78, `ocx-shim: OCX_BINARY_PIN must be an absolute path` |
| empty `OCX_BINARY_PIN` and ocx on `PATH` | works (falls back to `PATH`) |
| 0.6.8 as `ocx` on `PATH` | exit 65, `'ninja' is not an interface name declared by ...` (no version check by the shim) |
| pin only, no `OCX_HOME` | the shim resolves against the default store, never auto-pulls; exit 79 `resolves to sha256:... but is not installed` when the package is absent there |

**Refuted, corrected.** The first agent first wrote that the shim finds its home from its own location. It does not; it needs `OCX_HOME` exported. A shim or launcher run by a build needs both an absolute `OCX_BINARY_PIN` (or ocx on `PATH`) and `OCX_HOME` in the build environment. An eager launcher run directly without `OCX_HOME` exits 64 (`launcher exec: pkg-root must point inside <default home>/packages`). Confirmed (second agent: `no ocx` 78, pin only installs, relative pin message, 0.6.8 refusal message, no `OCX_HOME` gives `not installed`).

**7.6 A shim as the compiler.** Measured with `ocx.sh/ziglang/zig:0.15.2` on CMake 3.31.12 only. `-DCMAKE_C_COMPILER=<shim>` alone fails in `CMakeTestCCompiler` with `error: unknown command: -o`. With `-DCMAKE_C_COMPILER_ARG1=cc`, or `CC="<shim> cc"`, CMake identifies `Clang 20.1.2` and `try_compile` succeeds. Configure took 0.81 s with the shim and 0.70 s with the native zig (warm zig cache; 13 s with a cold zig cache, which is zig's cost). The toolchain shim reaches ocx through the absolute `ocx_path` in its `.launch` record, not through `PATH`: with `PATH=/usr/bin:/bin` it works; with the recorded path gone it prints `ocx-shim: failed to start /nonexistent/ocx: No such file or directory (os error 2)`, exits 74 and CMake stops with `Configuring incomplete`. Under lazy mode the first compiler identification inside `project()` downloads zig (8 s). The second agent re-ran the failure without `ARG1` and the success with `ARG1`; the rest is not re-checked. Only zig is a compiler-like package in the catalog of 159 repositories (no llvm, clang, gcc, mingw; ccache and sccache are launchers).

## 8. Platforms

**8.1 `-p` installs foreign content.** `env -p windows/amd64` and `env -p darwin/arm64` exit 0, download the foreign leaf (the digest in `package` changes, for ninja `sha256:b209...` on windows), and keep the row form (link path, key `PATH`, no `.exe`). They also re-point `$PROJECT/.ocx/toolchain/links/default/<binding>` to the foreign package; the last run wins. `env` must not be used to inspect another platform from a shared project directory.

```
$ $OCX --format json --project $PROJECT/ocx.toml env -p windows/amd64
exit 0
```

Confirmed (install of the windows leaf and the changed link target).

**8.2 A linux platform string needs the libc.** `env -p linux/arm64` and `-p linux/amd64` exit 78 with ``no 'linux/arm64' leaf for binding 'ninja' at the locked version; run ocx update ...`` because lock keys carry the libc (`linux/arm64+libc.glibc`). `-p linux/arm64+libc.glibc` works. `-p bogus/os` exits 64. Confirmed.

```
$ $OCX --format json --project $PROJECT/ocx.toml env -p linux/arm64
exit 78
```

**8.3 `package env -p windows/amd64` and lazy form.** `package env -p windows/amd64 <id>` installs the windows leaf and returns store-path rows with the windows digest (JDK: `PATH .../content/bin` and `JAVA_HOME .../content`, 299 MB). `package env --lazy-mode always <id>` installs nothing and returns the shim-directory row (no `package`) and a `PATH` row pointing at a store path that does not exist yet. Confirmed for the lazy form; the windows install was not re-run. Under a deferred package a `ROOT` lookup would therefore name a path that is absent.

**8.4 Windows and macOS spelling.** `-p windows/amd64` run on Linux still printed `PATH` and shims without `.exe`. The Windows spelling is open (section 22).

## 9. Environment variables ocx reads and exports

**9.1 Variables the canary reads that matter here.** `OCX_QUIET`, `OCX_FORMAT`, `OCX_LAZY_MODE`, `OCX_NO_CONSENT`, `OCX_OFFLINE`, `OCX_JOBS`, `OCX_HOME`, `OCX_BINARY_PIN`. Each is covered in the section named in the table.

| Variable | Effect | Section |
|---|---|---|
| `OCX_QUIET=1` | empties every successful report | 9.3 |
| `OCX_FORMAT=bogus` | falls back to table output, no error (first agent only; the second agent ran it with an explicit `--format json` and got JSON) | 9.4 |
| `OCX_LAZY_MODE` | `never` or `always`, case-insensitive; other value exits 78 | 7.1 |
| `OCX_NO_CONSENT` | no consent stamp, accepted by `exec` and `package exec` | 6.9 |
| `OCX_OFFLINE=1` | accepted, `status` unaffected | 4.4 |
| `OCX_JOBS` | limits parallel root-package pulls | 6.8 |
| `OCX_HOME` | the store; shims and launchers need it exported | 7.5 |
| `OCX_BINARY_PIN` | absolute path of an ocx binary for shims | 7.5, 9.2 |

**9.2 An outer ocx exports exactly two variables.** A ninja child run under `$OCX_PREV --project ... exec ninja -- ninja -f build.ninja` with a build file that runs `env | sort`, in `env -i PATH HOME=...`, saw `OCX_BINARY_PIN` (the absolute path of the running ocx) and `__OCX_ENV_STATE` (`2.<blob>`) and nothing else from ocx. The canary as outer process exports the same two names; the diff of the variable names is empty. `OCX_HOME`, `OCX_PROJECT` and `OCX_OFFLINE` appear only when the caller sets them.

```
$ env -i PATH=$PATH HOME=$S/home $OCX_PREV --project $PROJECT/ocx.toml exec ninja -- ninja -f build.ninja
exit 0
OCX_BINARY_PIN=$OCX_PREV
```

Confirmed (both outer binaries). Not measured: whether `OCX_HOME` is exported by an outer ocx during `package exec` or launchers.

**9.3 `OCX_QUIET=1` empties reports, not errors.** `version`, `status` and `env` exit 0 with 0 bytes on stdout and stderr, with and without `--format json`. A stale-lock error still emits (stdout 324 bytes, stderr 134 bytes, exit 65). Non-JSON `env` with `OCX_QUIET=1` exits 0 with empty stdout and a 71-byte stderr warning (`warning: default output is not eval-safe; use --shell=bash to activate`). The module must remove `OCX_QUIET` from the environment of every call whose report it reads.

```
$ OCX_QUIET=1 $OCX --format json --project $PROJECT/ocx.toml status | wc -c
0
```

Confirmed (the non-JSON `env` case was added by the second agent).

**9.4 Unknown and removed variables do not fail.** `OCX_FOO=1`, `OCX_GLOBAL=1`, `OCX_GLOBAL=0`, `OCX_BINARY_PIN=foo`, `OCX_FORMAT=bogus` all exit 0 with empty stderr and 593 bytes of stdout. `OCX_GLOBAL` is ignored: the global tier is only the flag `-g/--global` before the subcommand.

**9.5 The canary tolerates the variables 0.6.8 exports.** With `OCX_BINARY_PIN` pointing at 0.6.8, a nonexistent pin, or 0.6.8's `__OCX_ENV_STATE` (or a stale one), the canary `version`, `status`, `env` and `exec` exit 0 with empty stderr. Without `--project` and with `__OCX_ENV_STATE` set, the canary still picks the project tier; 0.6.8 on `PATH` forces the global tier. 0.6.8 with `OCX_BINARY_PIN=<canary>` exits 0 without a warning. `OCX_BINARY_PIN` is therefore a hint, not the path of the canary itself. Confirmed.

## 10. Release archive layout and targets

All of this was read from the release script in the ocx repository (`scripts/release_assets.py`, `.github/workflows/release.yml`) and checked against the real 0.6.8 archives. No 0.7.0 archive existed.

**10.1 Eight targets.** `x86_64` and `aarch64` for `unknown-linux-gnu`, `unknown-linux-musl`, `apple-darwin` and `pc-windows-gnullvm`. Windows shipped as `pc-windows-msvc` up to 0.6.6 and as `gnullvm` from 0.6.7. `setup.ocx.sh/dist.json` has eight rows for each of 0.6.4 to 0.6.8, one channel (`stable`), latest version 0.6.8. Confirmed.

```
$ curl -s https://setup.ocx.sh/dist.json | jq -r '.releases[].filename' | sort -u
```

**10.2 Archive names.** `ocx-<target>.zip` for Windows, `ocx-<target>.tar.gz` otherwise. Confirmed.

**10.3 The layouts differ.** The `.tar.gz` has a top directory: `ocx-<target>/{CHANGELOG.md, LICENSE, LICENSE-THIRD-PARTY.md, README.md, ocx}`, mode 0755 for `ocx`. The Windows `.zip` is flat: `CHANGELOG.md, LICENSE, LICENSE-THIRD-PARTY.md, README.md, ocx.exe`. The release job confirms it (`binary="$stage/ocx-${asset}/ocx"` for tar, `binary="$stage/ocx.exe"` for zip).

```
$ tar -tzf ocx-x86_64-unknown-linux-gnu.tar.gz
ocx-x86_64-unknown-linux-gnu/ocx
$ /usr/bin/python3 -I -c "import zipfile,sys;print(zipfile.ZipFile(sys.argv[1]).namelist())" ocx-x86_64-pc-windows-gnullvm.zip
['CHANGELOG.md', 'LICENSE', 'LICENSE-THIRD-PARTY.md', 'README.md', 'ocx.exe']
```

Confirmed (musl and darwin tarballs and the windows zip; the sha256 of the darwin tarball and the zip equals the `dist.json` row).

**10.4 The installer in `www-setup` also accepts a flat archive root as a fallback, and an `msvc`-named nesting for the fallback row.** It maps `gnullvm` to `msvc` for pre-rename releases. The real tarballs are nested. Single source (read from source, `install.sh`).

**10.5 Release container platforms are six rows.** The OCI platforms of the release job are musl, darwin and gnullvm only; the eight-target archives cover both gnu and musl Linux. Single source.

## 11. CMake `find_program` and its validator

**11.1 The validator signature is `function(<result-var-name> <path>)`.** The validator receives first the name of the result variable and then the candidate path. A validator written `(path result)` receives the literal `CMAKE_FIND_PROGRAM_VALIDATOR_STATUS` as its path and fails with `file failed to open ... CMAKE_FIND_PROGRAM_VALIDATOR_STATUS`.

```
$ $CMAKE -P fd/t.cmake        # find_program(X NAMES tool HINTS d1 d2 d3 NO_DEFAULT_PATH NO_CACHE VALIDATOR fn)
exit 0
-- validator called: .../d1/tool ... .../d2/tool
```

Confirmed on 3.25.2, 3.31.12, 4.4.6.

**11.2 First hit rejected, second accepted.** With `HINTS d1 d2 d3` where the validator rejects d1 and accepts d2, the validator runs on d1 then d2, not on d3, and the result is `d2/tool`. `PATHS` behaves the same. With every candidate rejected the result is `<var>-NOTFOUND`. Confirmed.

**11.3 `NO_CACHE` keeps the cache clean.** Without `NO_CACHE` the result is stored as `X3:FILEPATH=.../d2/tool` in `CMakeCache.txt`. With it, `$CACHE{X1}` is empty afterwards. Confirmed (not re-run for the cache variable; the validator behaviour was).

**11.4 A cached value skips the validator.** A second `find_program` for a cached variable calls no validator, in the same run and on a second configure, so a stale cached path is never revalidated. The result must not be cached when it has to be re-checked on every configure. Not re-checked.

**11.5 Windows and macOS.** Not measured (22).

## 12. Archive listing and extraction

**12.1 `cmake -E tar tf` lists one member per line.** Exit 0 on every archive. The names are verbatim, no mode or size. A `.tar.gz` lists directory entries with a trailing slash (`ocx-x86_64-unknown-linux-musl/`); a `.zip` has none. A `..` member and an absolute member are printed unchanged. A symlink member is listed like a file with nothing marking it.

```
$ $CMAKE -E tar tf $S/ar/hostile.tar
exit 0
../evil
```

Confirmed (tar and zip hostile listings on all three versions).

**12.2 `file(ARCHIVE_EXTRACT ... PATTERNS <member>)` extracts only that member.** On `.tar.gz` and `.zip`, on all three versions; the destination holds only `ocx-x86_64-unknown-linux-musl/ocx` and the top directory component is kept.

```
$ $CMAKE -P ar/x.cmake        # file(ARCHIVE_EXTRACT INPUT good.tar.gz DESTINATION d PATTERNS ocx-x86_64-unknown-linux-musl/ocx)
exit 0
```

Confirmed.

**12.3 `LIST_ONLY` has no result variable.** It prints to stdout. Capture needs a child `cmake -P` through `execute_process(OUTPUT_VARIABLE)`. `cmake -E tar tf` through `execute_process` is simpler. Not re-checked (3.25 and 4.4 tried).

**12.4 Path traversal at the floor.** A full extract of an archive with a `../evil` member writes the file outside the destination, with exit 0, on 3.25.2 and 3.31.12, for tar and zip; the tar's absolute member is written at its absolute path. CMake 4.4.6 stops with `CMake Error: Problem with archive_write_header(): Path contains '..'` and exit 1, and members before the bad one are already on disk. The absolute member was not tested alone on 4.4.6. The module must list the archive and refuse a `..` or absolute member before extracting.

```
$ $CMAKE -P ar/full.cmake        # full extract of hostile.tar into $S/n/dest
3.25, 3.31: exit 0, $S/n/evil exists
4.4: exit 1, Path contains '..'
```

Confirmed (the second agent saw both outcomes).

**12.5 A symlink is detectable after extraction only.** Extraction creates the link (`ocx -> /etc/passwd`) without error. `if(IS_SYMLINK <path>)` is true for it and `file(READ_SYMLINK)` returns the target; a regular sibling is false. Not re-checked.

## 13. `file(RENAME)` and `file(LOCK)`

**13.1 `RENAME ... NO_REPLACE` of a directory onto a missing destination fails on Linux.** Result table, identical on all three versions:

| Case | `RESULT` |
|---|---|
| directory onto an existing empty directory | `NO_REPLACE` |
| directory onto an existing non-empty directory | `NO_REPLACE` |
| directory onto a destination that does not exist | `Operation not permitted`; nothing moved |
| file onto an existing file | `NO_REPLACE` |
| file onto a missing name | `0` |
| plain `RENAME`, directory onto a missing name | `0` |

```
$ $CMAKE -P rn/t.cmake        # file(RENAME src dst NO_REPLACE RESULT r), dst missing
exit 0
r=Operation not permitted
```

Confirmed, also on a tmpfs. The syscall behind it was not traced (the trace was blocked), so the cause is unknown. Install a directory with plain `RENAME` under `file(LOCK)` and an existence check.

**13.2 `file(LOCK <f> GUARD FUNCTION TIMEOUT n)` is a cross-process mutex.** Process A holds the lock for 3 s and process B starts 1 s later: B waits and acquires with result `0` when A's function returns (4 s after start on 4.4.6). With `TIMEOUT 1` against a 4 s holder, B returns `Timeout reached` after about 1 s. A timeout is not fatal, so `RESULT_VARIABLE` must be checked.

```
$ $CMAKE -P rn/lockB.cmake        # file(LOCK $S/f GUARD FUNCTION TIMEOUT 1 RESULT_VARIABLE r), A holds 4 s
exit 0
r=Timeout reached
```

Confirmed (timeout string re-run; the waiting acquisition was measured by the first agent on all three versions).

## 14. `file(DOWNLOAD)`

All runs used local Python servers (http on one port, https with a self-signed certificate, SAN `localhost` and `127.0.0.1`, on another).

**14.1 STATUS for TLS.** `TLS_VERIFY ON TLS_CAINFO cert.pem` gives `0;"No error"` and correct content. Without `TLS_CAINFO` the status is `60;"SSL peer certificate or SSH remote key was not OK"` and an empty file is left. `TLS_VERIFY OFF` gives `0;"No error"`. Same on all versions.

```
$ $CMAKE -P dl/tls.cmake        # file(DOWNLOAD https://localhost:$PORT/ok.txt $S/o STATUS s TLS_VERIFY ON)
exit 0
s=60;"SSL peer certificate or SSH remote key was not OK"
```

Not re-checked.

**14.2 STATUS does not carry the HTTP code.** HTTP 404, 500 and 429 all give `22;"HTTP response code said error"`. A refused connection gives `7;"Couldn't connect to server"` on 3.25 and `7;"Could not connect to server"` on 3.31 and 4.4 (the wording differs, the code does not). A timeout (`TIMEOUT 2` and `INACTIVITY_TIMEOUT 2` against a 12 s server) gives `28;"Timeout was reached"`. Every failure leaves an empty file at the destination, and the module must delete it. Without a `STATUS` argument a 404 is silent: no error, exit 0. The `LOG` output holds `The requested URL returned error: 404` for the 404; the `LOG` text for 500 and 429 was not captured.

```
$ $CMAKE -P dl/404.cmake        # file(DOWNLOAD http://127.0.0.1:$PORT/missing $S/o STATUS s)
exit 0
s=22;"HTTP response code said error"
```

Confirmed for the 404 and the empty file (the second agent re-ran only the 404). Not re-checked for 500, 429, refused and timeout.

**14.3 `EXPECTED_HASH` mismatch is a fatal error.** It is fatal even when `STATUS` is given, exit 1, and the wrong file stays on disk (12 bytes). The algorithm must be spelled `SHA256=<hex>`; `sha256=` is itself a fatal error `file DOWNLOAD EXPECTED_HASH given unknown ALGO: sha256`. A match gives `0;"No error"` and exit 0. 3.25 adds a `status:` line and 4.4 quotes the path with `"` instead of `[ ]`.

```
$ $CMAKE -P dl/hash.cmake        # file(DOWNLOAD $URL $S/out.bin STATUS s EXPECTED_HASH SHA256=000...0)
exit 1
CMake Error at dl.cmake:26 (file):
  file DOWNLOAD HASH mismatch
```

Confirmed.

**14.4 An https URL that redirects to http is followed silently.** `STATUS` is `0;"No error"` and the content is fetched from the http URL. `LOG` lists the hops (`GET /redir-http HTTP/1.1`, `HTTP/1.0 302 Found`, `Location: http://127.0.0.1:18080/ok.txt`, `Issue another request to this URL: 'http://127.0.0.1:18080/ok.txt'`, `GET /ok.txt HTTP/1.0`). No option to forbid it was tried; whether one exists was not tested. An https to https redirect was not tested. Not re-checked.

**14.5 What the `LOG` exposes.** For the URL `http://user:S3CRETPW@host/ok.txt?token=QTOK123`, `STATUS` and the error text of a 404, of a hash mismatch and of a missing-`STATUS` run contain neither the user, the password nor the token (grep count 0). The `LOG` output contains `Server auth using Basic with user 'user'`, `GET /ok.txt?token=QTOK123 HTTP/1.1` and `Authorization: Basic dXNlcjpTM0NSRVRQVw==`, which is the base64 of `user:password`. The `LOG` variable must never be printed when a URL carries a credential or a token. Not re-checked.

## 15. `cmake -E env`

**15.1 `--unset` and `NAME=VALUE`.** `cmake -E env --unset=C "A=has space" "B=semi;colon" -- sh one "two words"` gives `A=has space`, `B=semi;colon`, `C` unset, and the arguments `one` and `two words` intact. `--unset=A --unset=B C=3 --` works. Identical on 3.25.2, 3.31.12 and 4.4.6, with Ninja and with Unix Makefiles.

```
$ $CMAKE -E env --unset=C "A=has space" "B=semi;colon" -- sh -c 'echo "[$A][$B][${C-unset}]"'
exit 0
[has space][semi;colon][unset]
```

Confirmed (`--unset` and `$<SEMICOLON>` on Ninja were re-run).

**15.2 A semicolon inside a value.** In an unquoted `${LIST}` an element with a bare `;` splits into two arguments (`-E env A=elem with B=b -- ...` then tries to run `with`). `A=elem\;with` arrives as `A=elem;with`; a quoted literal `"A=p\;q"` keeps the backslash. `$<JOIN:/x/a;/x/b,$<SEMICOLON>>` gives `A=/x/a;/x/b`; `$<JOIN:...,\;>` gives `/x/a\;/x/b` with the backslash. Use `$<SEMICOLON>` in a generator-expression `JOIN`, or a quoted literal. Confirmed for `$<SEMICOLON>`; the other cases were not re-run.

**15.3 Windows `cmd.exe` quoting** was not measured (22).

## 16. `execute_process`

**16.1 Timeout result is text.** `execute_process(COMMAND sleep 5 TIMEOUT 1 RESULT_VARIABLE r RESULTS_VARIABLE rs)` sets both to the string `Process terminated due to timeout`, with empty output, on all three versions. The result must be tested as text, not as a number.

```
$ $CMAKE -P misc/ep.cmake
exit 0
r=Process terminated due to timeout
```

Confirmed.

**16.2 A missing executable.** The result is `No such file or directory` on 3.25.2 and `no such file or directory` (lower case) on 3.31.12 and 4.4.6. A comparison must ignore case or not use the text. An exit code 3 gives `3`. Not re-checked.

**16.3 `ENCODING UTF-8`** decodes `héllo ✓` correctly. Not re-checked.

## 17. `string(JSON)`

**17.1 Numbers.** `4294967296`, `-3000000000`, `9007199254740991` and `9007199254740993` (above 2^53) come back as the literal text. `1.5` returns `1.5`, `true` returns `ON`, `null` returns empty with type `NULL`. `math(EXPR)` handles 2^32+1. Confirmed (the large integers and the type results).

```
$ $CMAKE -P misc/js.cmake
exit 0
9007199254740993
```

**17.2 `ERROR_VARIABLE` is `NOTFOUND` on success.** It is the string `NOTFOUND`, which is falsy, not an empty string. A missing member gives the output `missing-NOTFOUND` and the error `member 'missing' not found`. An out-of-range index gives `expected an index less than 2 got '5'`. Bad JSON gives `failed parsing json string: ...` (4.4 echoes the input). Test with `if(err)`, never with `STREQUAL ""`. Confirmed.

**17.3 Arrays and keys with a space.** `string(JSON n LENGTH <arr>)` then `string(JSON v GET <arr> <i> <key>)` in `foreach(RANGE)` works. A key with a space (`"package env"`) is one quoted argument, and `MEMBER ... "package env" 0` returns the first key. Confirmed on all three versions (first agent), re-run partly.

**17.4 An empty array is not safe in `foreach(RANGE 0 <len-1>)`.** With length 0 the loop `foreach(i RANGE 0 -1)` runs for `i=0` and `i=-1` on all three versions. Test `len GREATER 0` first. Confirmed (found by the second agent).

## 18. `find_package_handle_standard_args`

**18.1 A prerelease suffix is ignored by the version compare.** With `VERSION_VAR` set to `0.7.0-canary_20261215193821`, to `0.7.0`, or to `0.7.0-canary+20261215193821`, the results are identical on all three versions: `find_package(x 0.7)` true, `0.7.0` true, `0.7 EXACT` true, `0.7.0 EXACT` true, `0.7.1` false, `0.8` false, `0.7.0.1` false (a request for `0.6` was true in the first emulation). So FPHSA cannot tell a canary from the release, and the module must do its own prerelease and floor check.

```
$ $CMAKE -S fp2 -B b && ...        # a MODULE Findocxx sets VERSION_VAR; find_package(ocxx 0.7.0 EXACT)
exit 0
ocxx_FOUND=TRUE
```

Confirmed (canary and metadata versions satisfy 0.7 and `0.7.0 EXACT`; 0.7.1, 0.8, 0.6 EXACT false).

## 19. The top-level include

`CMAKE_PROJECT_TOP_LEVEL_INCLUDES` names a file that runs inside `project()`. The tests used `project(P C)` with `-G Ninja -DCMAKE_MAKE_PROGRAM=<ninja>`.

**19.1 What is set when it runs.** `PROJECT_NAME=P`, `CMAKE_PROJECT_NAME=P`, `CMAKE_SYSTEM_NAME=Linux`, `CMAKE_GENERATOR=Ninja`, `CMAKE_MAKE_PROGRAM` when given with `-D` (the generator lookup runs before the include, see 19.4), `PROJECT_BINARY_DIR`. Not set: `CMAKE_C_COMPILER` (empty), `CMAKE_C_COMPILER_LOADED`, `ENABLED_LANGUAGES`. A plain `include()` before `project()` sees none of them. After `project()` the compiler is `/usr/bin/cc` and `ENABLED_LANGUAGES` is `C`. Identical on all three versions. If `-DCMAKE_C_COMPILER=mycc` is given, the include reads `mycc`, the raw value, not a path. Confirmed.

```
$ $CMAKE -S $S/a -B $S/a/b -G Ninja -DCMAKE_PROJECT_TOP_LEVEL_INCLUDES=$S/a/tl.cmake -DCMAKE_MAKE_PROGRAM=$NINJA
exit 0
-- TL PN=[P] SYS=[Linux] GEN=[Ninja] EL=[]
```

**19.2 How a command detects the pass.** There is no dedicated variable. `PROJECT_NAME AND NOT ENABLED_LANGUAGES` is true only inside the pass. The GLOBAL property `ENABLED_LANGUAGES` is empty before `project()` and in the pass, `NONE` after `project(P NONE)`, `C` after `project(P C)`, `C;CXX` after `project(P)`, `C;NONE` after `project(P NONE)` plus `enable_language(C)`. Use `get_property(GLOBAL ENABLED_LANGUAGES)` non-empty as "project() has finished". `CMAKE_<LANG>_COMPILER_LOADED` is not usable: it stays empty after `project(P NONE)`. `CMAKE_PARENT_LIST_FILE` names the listed file only for a direct include. Confirmed (pre, in-pass, `NONE`, `C`, `CLOAD=1`).

**19.3 A compiler found through `CMAKE_PROGRAM_PATH` set in the include.** With `-DCMAKE_C_COMPILER=mycc -DCMAKE_CXX_COMPILER=myc++` and an include that does `list(PREPEND CMAKE_PROGRAM_PATH <alt>)`, CMake finds the compiler: `CMAKE_C_COMPILER:STRING=<alt>/mycc` (full path), ID `GNU`, `try_compile` true. Setting `ENV{PATH}` instead gives the same result. Without the include: `is not a full path and was not found in the PATH` and `CMAKE_C_COMPILER:UNINITIALIZED=mycc`. With Unix Makefiles the result is the same. Without `-DCMAKE_C_COMPILER`, a directory holding `cc` and `c++` on `CMAKE_PROGRAM_PATH` beats `/usr/bin/cc`. Recommendation, not measured: prefer `CMAKE_PROGRAM_PATH`, which leaks no process-environment change into build-time children. Confirmed.

**19.4 The generator program is not reachable from the include.** With `PATH=/usr/bin:/bin` (no ninja) and the include adding the ninja directory to `CMAKE_PROGRAM_PATH` or `ENV{PATH}`, configure fails with exit 1: `CMake was unable to find a build program corresponding to "Ninja". CMAKE_MAKE_PROGRAM is not set.` and `CMAKE_MAKE_PROGRAM:FILEPATH=CMAKE_MAKE_PROGRAM-NOTFOUND`. The include's own message never prints: the lookup runs inside `project()` before the include. What works: `-DCMAKE_MAKE_PROGRAM=<ninja>`, `-DCMAKE_PROGRAM_PATH=<dir>`, or `set(CMAKE_PROGRAM_PATH <dir>)` or `set(ENV{PATH} ...)` in `CMakeLists.txt` before `project()`. Unix Makefiles with `make` absent was not measured. Confirmed (Ninja).

```
$ env PATH=/usr/bin:/bin $CMAKE -S $S/c -B $S/c/b -G Ninja -DCMAKE_PROJECT_TOP_LEVEL_INCLUDES=$S/c/tl.cmake
exit 1
CMake Error: CMake was unable to find a build program corresponding to "Ninja".  CMAKE_MAKE_PROGRAM is not set.
```

**19.5 `CMAKE_PREFIX_PATH` prepended in the include.** `list(PREPEND CMAKE_PREFIX_PATH <pfx>)` makes a later `find_package(Foo 1.0 REQUIRED)` find `<pfx>/lib/cmake/Foo`, `Foo_DIR` set. Without the include it is a `CMake Error ... (find_package)`. A prefix config package needs a `FooConfigVersion.cmake` when a version is requested; without it the message is `Could not find a configuration file for package "Foo" that is compatible with requested version "1.0".` Not re-checked.

**19.6 `CMAKE_CONFIGURE_DEPENDS` set in the include is honoured.** `set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS <file>)` makes the next `ninja` after `touch <file>` print `[0/1] Re-running CMake...`, and the one after `no work to do`. Without the line there is no rerun. Ninja only; Unix Makefiles was not measured. Confirmed.

**19.7 State in `PARENT_SCOPE` and GLOBAL properties.** A `set(... PARENT_SCOPE)` in a function sets the caller's variable. `add_subdirectory` children inherit variables by copy at entry. A variable set in a subdirectory, even through a function, is not visible in the parent or siblings. A GLOBAL property and a `CACHE INTERNAL` entry set in a subdirectory are visible at the top. Identical on all three versions. State shared across directories lives in a GLOBAL property. Not re-checked.

**19.8 Presets.** CMake 3.25.2 accepts a preset `version` up to 6 and rejects 7 with `Unrecognized "version" field`. 3.31.12 accepts up to 10 and rejects 11. 4.4.6 accepts 11. Confirmed (3.25.2: 6 accepted, 7 rejected).

```
$ $CMAKE --list-presets        # CMakePresets.json with "version": 7
exit 1
Unrecognized "version" field
```

## 20. The dependency provider

**20.1 `cmake_language(SET_DEPENDENCY_PROVIDER)` can be called from a function in an included file.** Called directly in the listed file, and from a function defined in a second file that the listed file includes, both work on all three versions with identical output. The restriction is on when the call is made (while the first `project()` processes the listed files), not on where the function is defined. Confirmed.

**20.2 Outside the pass it is a hard error.** Called from `CMakeLists.txt` after `project()`, and also before `project()`, the error is the same on all three versions: `cmake_language Dependency providers can only be set as part of the first call to project(). More specifically, cmake_language(SET_DEPENDENCY_PROVIDER) can only be called while the first project() command processes files listed in CMAKE_PROJECT_TOP_LEVEL_INCLUDES.` It is reported at the `cmake_language` line inside the function, with the caller in the call stack, and it does not name the consumer's mistake. A registration function should check `PROJECT_NAME AND NOT ENABLED_LANGUAGES` first. Confirmed.

```
$ $CMAKE -S $S/f/g -B $S/f/g/b        # register_provider() called from CMakeLists.txt after project()
exit 1
CMake Error at provider.cmake:12 (cmake_language):
```

**20.3 The provider contract.** The provider macro receives the method (`FIND_PACKAGE`), the package name and the rest verbatim: `find_package(Foo 1.0 REQUIRED)` gives `ARGN=[1.0;REQUIRED]`; `(Foo 1.0 EXACT QUIET COMPONENTS a b)` gives `[1.0;EXACT;QUIET;COMPONENTS;a;b]`; `(Bar QUIET)` gives `[QUIET]`; `(Foo CONFIG)` gives `[CONFIG]`. A macro that sets `Foo_ROOT` and calls `find_package(Foo ${ARGN} BYPASS_PROVIDER)` serves Foo (`Foo_DIR=<pfx1>/lib/cmake/Foo`). For a package it does not serve (Bar) the macro does nothing and the call falls through: `Bar_FOUND=0`, `QUIET` honoured, no error. Confirmed.

**20.4 Macro trap.** Macro parameters are text substitution, not variables. A bare `if(pkg STREQUAL "Foo")` is false; write `if("${pkg}" STREQUAL "Foo")`. The first run failed with `By not providing FindFoo.cmake ...` for this reason. Confirmed.

**20.5 The provider sees later state.** The macro runs at `find_package` time in the caller's scope, so a normal variable and a GLOBAL property set later in `CMakeLists.txt` than the include are both visible. Not re-checked.

**20.6 A cached `<name>_DIR` pins the old prefix.** With `Foo_ROOT` set as `CACHE PATH ... FORCE` on every configure, a second configure in the same build directory with a different prefix still returns `Foo_DIR=pfx1` (`Foo_ROOT` itself updates). With `unset(Foo_DIR CACHE)` before the `BYPASS_PROVIDER` call the result follows the prefix (pfx1, pfx2, pfx1). Identical on all three versions. Confirmed.

```
$ $CMAKE -S $S/f/s -B $S/f/s/b -DPFX=$S/pfx2        # second configure, same build directory
exit 0
Foo_DIR=pfx1 MARK=1        # without unset(Foo_DIR CACHE)
Foo_DIR=pfx2 MARK=2        # with it
```

## 21. Imported executables

**21.1 `add_executable(<ns>::<tool> IMPORTED GLOBAL)` created in the include, or in a function called from it, works as a command.** `add_custom_command(COMMAND ns::t DEPENDS ns::t)`, `COMMAND $<TARGET_FILE:ns::t>`, `add_test(COMMAND ns::t)` and `add_test(COMMAND $<TARGET_FILE:ns::t>)` all work. The build produced the four outputs, `ctest` passed 4 of 4, `IMPORTED_GLOBAL` is `TRUE`. Identical on all three versions with Ninja. Used from `add_subdirectory` scope: not tested. Confirmed (ctest 2 of 2 in the re-run).

```
$ $CMAKE --build $S/h/b && ctest --test-dir $S/h/b
exit 0
100% tests passed, 0 tests failed out of 4
```

**21.2 A missing `IMPORTED_LOCATION` fails only at build time.** Configure and generate exit 0 with no warning. With `DEPENDS ns::tool`, Ninja: `ninja: error: '<file>', needed by 'out_direct.txt', missing and no known rule to make it`. Without `DEPENDS`: `FAILED: [code=127] x.txt` and `/bin/sh: 1: <file>: not found`. Unix Makefiles: `gmake[2]: *** [...] Error 127`. `ctest` reports the tests as `***Not Run`. A lazy or absent tool path is a build-time failure; an earlier error needs a configure-time existence check. Confirmed (configure 0, then the Ninja error).

## 22. Not measured

Every Windows and macOS item, and the items the evidence marks open.

Windows and macOS (the CI test legs of the rewrite measured the items in sections 23 and 24; the rest below stays unmeasured).

- The `PATH` key spelling in `EnvVars` on Windows (`PATH` or `Path`) and `PATHEXT` behaviour. A `-p windows/amd64` run on Linux still prints `PATH` and shims without `.exe`.
- `.exe` shims with `find_program`, and which of `.exe`, `.cmd`, `.bat` CMake matches; the plan refuses `.bat` and `.cmd` candidates.
- `file(RENAME)` of a directory onto a destination, and of a running `.exe`; `file(LOCK)` through `LockFileEx` or `fcntl`.
- `TLS_CAINFO` with the platform TLS backend (Schannel, Secure Transport), and whether `STATUS` is still 60 for a certificate failure.
- `cmd.exe` quoting of the `cmake -E env` prefix.
- Shims and launchers on macOS and Windows; a shim as a compiler on either.
- A real ocx 0.7.0 release archive. None existed; the layout in section 10 is read from the release script and checked on 0.6.8 archives.

Open on Linux.

- A network-namespace block of `status`. `unshare -rn` was denied (`write failed /proc/self/uid_map: Operation not permitted`). A `strace` connect count and `OCX_OFFLINE=1` with a dead proxy stand in for it.
- A `PATH` row with several directories. None of seven packages exported one.
- The element shape of `advisories[]`. It was empty in every run and no advisory-producing package was found.
- `exec --isolate` and `exec --clean`: whether they hide host tools such as `sh`. Only the help lists them.
- Whether `OCX_HOME` is exported by an outer ocx during `package exec` or a launcher. The clean-environment run covered `exec` of a project tool only.
- The 0.6.8 outer process with the canary as child: only the two variables were set by hand, so the command lookup under a real 0.6.8 outer is emulated.
- Why `ocx lock` installed the packages for one project and not for another, and why a re-lock installs nothing.
- Entry-point packages beyond pipx, and a registry-wide census of `CMAKE_PREFIX_PATH`.
- A CMake package config in a real package: none exists in the catalog. Protobuf and zstd were not usable (zstd has no linux leaf, protoc ships no `lib`).
- The `LOG` text of an HTTP 500 and 429 download; an https to https redirect; any option to forbid an https to http redirect.
- The syscall behind `RENAME ... NO_REPLACE` failing for a directory.
- An absolute-path archive member under CMake 4.4.6 on its own.
- Unix Makefiles with `make` absent from `PATH`; `CMAKE_CONFIGURE_DEPENDS` rerun under Unix Makefiles.
- A shim as the compiler on CMake 3.25.2 and 4.4.6.
- A compiler other than zig from a package; none is in the catalog.
- An imported tool used from `add_subdirectory` scope.
- A provider for the `FETCHCONTENT_MAKEAVAILABLE_SERIALIZED` method (only `FIND_PACKAGE` was tried).
- Generators other than Ninja 1.13.2 and Unix Makefiles.

## 23. Windows

Measured on the `windows-latest` runner of pull request 13 (CMake 3.25.2, 3.31.12 and 4.4.6, ocx canary target `x86_64-pc-windows-gnullvm`, Python 3.12, `openssl` 3.6 from Git for Windows). 494 tests, 27 skipped (9 cases times 3 legs, all for the fake `ocx` script or `chmod -x`), 0 failed.

**23.1 Schannel does not match an IP address against the certificate's IP SAN.** CMake 3.25.2 (curl 7.86, Schannel) with `TLS_CAINFO` on a self-signed certificate that has `subjectAltName=DNS:localhost,IP:127.0.0.1`, URL `https://127.0.0.1:<port>/`: STATUS `60;"SSL peer certificate or SSH remote key was not OK"`, log `schannel: connection hostname (127.0.0.1) did not match against certificate name (localhost)`. The same URL with `localhost` works, so does `TLS_VERIFY OFF`. Without `TLS_CAINFO` the log says `SEC_E_UNTRUSTED_ROOT`. `TLS_CAINFO` is honoured (`schannel: added 1 certificate(s) from CA file`). Error 60 stays the certificate-failure status. Fix in the tests: the HTTPS side is addressed as `localhost`.

**23.2 `Path.write_text` in text mode writes CRLF.** A manifest served under its own sha256 name then hashes differently from the text that was hashed. Write fixture bytes with `write_bytes`.

**23.3 Passing without change.** `.exe` name of the canary and its handshake, `%LOCALAPPDATA%` as the default cache root, `file(RENAME)` of the staging directory, `file(LOCK)`, `cmake -E tar` of a flat zip and of the `.tar.gz` with the `ocx-<target>/ocx.exe` member, the `PATH` row, member checks (`..`, absolute, symlink), the `cmake -E env` prefix. A garbage `fake.exe` stands in for "did not run". A shell script cannot stand in for an `.exe`; the cases that need a fake `ocx` use the compiled stand-in of 23.9.

**23.4 The slim Python build keeps `python.exe` in a `python` directory.** `python-build-standalone:slim-3.14.9` on Windows: the `PATH` row of the binding is `<link>/content/python`, the executable `python.exe` sits there, and no `bin` directory exists. The prefix rule (parent of `bin`, else the row itself) gives `content/python`, which `Python3_ROOT` accepts. On Linux and macOS the row is `content/bin` and the prefix `content`.

**23.5 `file(REAL_PATH)` does not resolve a project link on CMake 3.25.2 and 3.31.12; 4.4.6 does (inferred from failing tests, no probe logs the `REAL_PATH` result).** The link under `.ocx/toolchain/links/<group>/<binding>/content` came back unchanged (the link type was not measured), so a root taken from it stayed the same when the package behind a binding changed and a stale `<Pkg>_DIR` survived. The module now also compares the digests of the binding, kept in the internal cache entry `__OCX_ROOT_KEY_<name>`.

**23.6 A `PATH` cache entry stores `/`.** `$CACHE{<name>_ROOT}` held `D:/...` while the row from `package env` held `D:\...`, so the comparison always differed and every configure dropped `<name>_DIR`. Convert the rows before comparing.

**23.7 A skip reason with a semicolon splits the CTest registration list.** The `list` output of the driver is read as a CMake list; one reason with `;` produced a test named by its second half and "already exists" errors.

**23.8 Passing without change, with the new suite.** The run form through Ninja and, where the runner and the CMake binary know the generator, through Visual Studio; a project path with a space; the warm store (`ocx pull` of the three fixture projects, 17 to 45 s on the runner); an offline configure and build with a warm store; the cold first use; `ocx_self_update` against the fixture server including `file(RENAME)` over an existing file. 1104 tests ran with the shell-script fake: 122 were skipped, 0 failed (670 s of test time). With the compiled stand-in of 23.9, 1108 tests ran (the fixture `fake_ocx/setup` is one more): 1091 passed, 17 skipped, 0 failed, 729 s of test time (13 minutes for the job). The skips are `chmod -x` (`row2_non_executable_source`), a directory mode (`su_unwritable_directory`), no make program (`surf_compiler_makefiles`), the Linux-only rename shim (`su_rollback_*`, 2 cases), each on 3 legs, and `run_form_other_generator` on CMake 3.25 and 3.31, which do not know the runner's Visual Studio 2026.

**23.9 A compiled stand-in for `ocx` runs on Windows.** `tests/ocxfake.c` (behaviour from a `<path>.conf` beside the copy) is built with the zig of the warm store (`ocx exec -g toolchain -- zig cc ... -lshell32`, 34 s on the runner including the first start of zig; `CommandLineToArgvW` lives in `shell32`). The module accepts a copy named `fake.exe` or `ocxw.exe` as a candidate, runs it through `execute_process`, and the forwarding to the canary with `CreateProcessW` (the original command line with the first token replaced, the standard handles passed on) kept stdout, stderr and the exit code intact: the 34 cases that skipped (handshake refusals, error mapping, policy and defaults, the `root_*`, `targets_*` and `surf_provider_*` cases) all pass, and so do their logged-call assertions. The cross-compile check of the C file ran on Linux with `zig cc -target x86_64-windows-gnu`.

**23.10 A link to a prefix stays a second `Python3_ROOT` row below CMake 4.4.** `surf_prefix_deduplicated` (prefix rows `<dir>/pfx` and `<dir>/link`, a symlink to `pfx`) gave `Python3_ROOT=<dir>/pfx;<dir>/link` on 3.25.2 and 3.31.12 and `<dir>/pfx` on 4.4.6: the same `file(REAL_PATH)` limit as 23.5. The case expects both rows on Windows below 4.4. The module documents the limit; it is not a defect found here.

## 24. macOS

Measured on the `macos-latest` runner (Apple silicon, target `aarch64-apple-darwin`, Python 3.15 from Homebrew). 494 tests, 0 skipped, 0 failed.

**24.1 `http.server.HTTPServer.server_bind` takes 30 s.** It calls `socket.getfqdn()`, a reverse lookup that stalls on the runner. Every server fixture cost 36 s, which made every dl case slow. Bind through `socketserver.TCPServer.server_bind` instead.

**24.2 CMake 3.25.2 failed with curl error 60 on the first macOS run; 3.31.12 and 4.4.6 passed.** The certificate then had no extended key usage and was reached by IP address. The next run added `extendedKeyUsage=serverAuth` in the same commit as the lookup fix, and all three legs pass with `TLS_CAINFO`. Which of the two changes cured 3.25.2 is not isolated.

**24.3 Passing without change.** `~/Library/Caches` as the default cache root, the unsuffixed `ocx` name, `chmod`, symlink and hardlink member checks.

**24.4 zig 0.15.2 cannot link against the macOS 26 SDK.** `zig cc` compiles and CMake identifies the compiler (Clang 20.1.2), but the link of the compiler check fails with `undefined symbol: __availability_version_check`, `_abort`, `_getenv` and others from `libcompiler_rt`. The compiler cases set `CMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY` and build a static library on macOS.

**24.5 The file system is case-insensitive.** `find_package(python3)` finds CMake's own `FindPython3.cmake` through `Findpython3.cmake` and fails under `-Werror=dev` with "The package name passed to find_package_handle_standard_args (Python3) does not match the name of the calling package (python3)". The case test for a provider that is case-sensitive no longer demands a clean configure on macOS and Windows.

**24.6 Passing without change, with the new suite.** The warm store (29 s on the runner), the run form through Ninja and Unix Makefiles, a project path with a space, the offline cases, the cold first use, the self-update cases. 1108 tests with the compiled stand-in (built by the system `cc`, because zig cannot link here), 1102 passed, 6 skipped (the two rename-shim cases times 3 legs, Linux only), 0 failed, 414 s of test time.

## 25. Upstream report: `archive_entry_escape` on macOS and Windows (filed as ocx-sh/ocx#872)

Filed on 2026-12-20 as [ocx-sh/ocx#872](https://github.com/ocx-sh/ocx/issues/872). The first observation is kept below. The reproduction after it confirmed the cause.

**What failed.** `ocx package env` of a linux/arm64 package exits 65 with the detail `archive_entry_escape` on the `macos-latest` and `windows-latest` runners, and passes on Linux. The CI run is `verify-basic` 50518039063 on commit 4a8f323 (jobs `Examples (macos-latest)`, `Examples (windows-latest)`, and the cast test `doc/guides-cross-build/target-root` in `Test (macos-latest)`; the example is `cross_build`, three CMake legs each, the same text every time).

| Item | Value |
|---|---|
| ocx | the canary `0.7.0-canary+20261215193821` (package `ocx.sh/ocx/cli:0.7.0-canary_20261215193821`; macOS digest `sha256:d3a63fb2d9effbb2b2e986b99ebcf2ad862f58c09d5a918e2fc23d4a212e4bcb`, `darwin/arm64`) |
| Command | `ocx --format json package env -p linux/arm64+libc.musl ocx.sh/astral-sh/python-build-standalone:slim-3.14.9`, run by `ocx_package(target PACKAGES ocx.sh/astral-sh/python-build-standalone:slim-3.14.9 PLATFORM linux/arm64+libc.musl ROOT)` in a toolchain file, with the module's environment prefix (`OCX_NO_CONSENT=1` and the other defaults), on a cold `OCX_HOME` |
| Package | `ocx.sh/astral-sh/python-build-standalone:slim-3.14.9@sha256:48bfc857291ad0e0c07b2ea6cf177e76ec1109ac48663bf5c3464c0fc3d2735b` (the digest ocx resolves on Linux for that platform, 86 MB extracted, 1833 files under `share/terminfo`) |
| Exit code | 65 |
| Error | `detail` `archive_entry_escape`; text, as the module printed it: `failed to find package: ocx.sh/astral-sh/python-build-standalone:slim-3.14.9 — dependency setup failed: archive entry 'share/terminfo/2/2621a' escapes the extraction root` |

**Reproduction (2026-12-20).** One workflow run on a scratch branch, [run 50588541679](https://github.com/ocx-sh/find_ocx/actions/runs/50588541679), ran the command of the table with the canary binary on `ubuntu-latest`, `macos-latest` and `windows-latest`, each time on an empty `OCX_HOME`. The cells are exit codes.

| Experiment | macOS | Windows | Ubuntu |
|---|---|---|---|
| The command of the table (`linux/arm64+libc.musl`) | 65 | 65 | 0 |
| The other Linux layers of the tag (`linux/amd64+libc.musl`, `linux/arm64+libc.glibc`) | 65 | 65 | 0 |
| Control `ocx.sh/fzf/fzf:0.76.0_20261215`, `linux/arm64+libc.musl` | 0 | 0 | 0 |
| Native layer of the tag (`darwin/arm64`, `windows/amd64`) | 0 | 0 | not run |
| `OCX_HOME` on a case-sensitive APFS volume | 0 | not run | not run |
| `OCX_HOME` below a directory with the NTFS case-sensitive attribute | not run | 65 | not run |
| `OCX_HOME` on ext4 with `casefold` | not run | not run | 65 |
| Newest canary `0.7.0-canary+20261218152107` | 65 | 65 | 0 |

The error document on stdout has `kind` `data_error`, `detail` `archive_entry_escape`, `retryable` false and `exit_code` 65, the same on macOS and Windows.

**Cause.** Confirmed by the runs: the failure follows the file system and the layer, not arm64. The Linux layers hold symlinks whose names differ only in case. `share/terminfo/2/2621A` and `2621a` are the first such pair in tar order, and a case-insensitive file system sees 33 colliding groups in all. The native layers hold none. Read from the ocx source at commit `d0250e48c`, and not isolated by a run: on macOS and Linux the check for a symlinked ancestor starts at the destination itself (`crates/ocx_util/src/archive/tar.rs` line 245, `crates/ocx_util/src/fs/symlink_walk.rs` line 65), so a case-insensitive lookup finds the first link at the name of the second. On Windows the link recorder folds names to lower case by compile target (`crates/ocx_util/src/archive/symlink_record.rs` lines 121 and 197), so a case-sensitive directory does not help there.

**What it means for this module.** A foreign Linux package with such names cannot be fetched on macOS or Windows until ocx changes. The `cross_build` example keeps `ocx.sh/fzf/fzf` (one file, `fzf`, an AArch64 ELF). The module needs no change: it prints the `error.message` of ocx and branches on the exit code.

**Not checked.** A tar that holds only one colliding pair of symlinks, and whether an ocx 0.6.x client unpacks the package on macOS.

## 26. macOS: a timed-out `execute_process` can hang up the whole process group

**Symptom.** From the commit that added `error_timeout_install_calls` (03af5cc) the `Test (macos-latest)` job hung at random. The step timeout and the job timeout never fired, the log was lost, and the server cancelled the job 5 minutes after the job timeout.

**Proven (macOS runners, `macos-latest`, shards of the scratch branch `diag/macos-stall`).**

- With the harness in its own process group under a watchdog, 7 of 15 shard runs died with `task: Signal received: hangup` (exit 129), and a loop over `-R error_timeout` died at its first start in 2 of 2. A dtrace showed the signal sent in the context of an exiting stand-in for `ocx` whose parent was pid 1, to every process of the group in the same instant.
- In the real CI shape (`task test` started by the step shell, no `setpgrp`, no watchdog) the step shell, `hosted-compute-agent`, `Runner.Listener` and `Runner.Worker` share one process group (`ps` in run 50575902953: step shell pid 1434, pgid 1003, the same pgid as the agent and both runner processes). Two unfixed shards (jobs 156058142559 and 156058142621, the harness of 6af79aa, a loop over `-R error_timeout`) lost the runner: the `Harness` step stayed `in_progress`, no log exists (the log API answers `BlobNotFound`), the 12 min job timeout (03:42:12) did not fire, and the server cancelled both jobs at 03:47:12 and 03:47:13 with the annotation `The job has exceeded the maximum execution time of 12m0s`.
- With every harness command in its own session, the same loop ran 23 and 22 rounds of the 6 timeout tests (run 50575902953, jobs 156058142432 and 156058142577) and 23 and 24 rounds (run 50577424139, jobs 156062828396 and 156062828587) with no death, no hang and no failed round. The full suite passed in both runs (1220 of 1220, jobs 156058142635 and 156062828591).

**Mechanism (fits every observation; the kernel path was not read in the XNU source).**

1. The cases `error_timeout` and `error_timeout_install_calls` set a 1 s limit, so the stand-in is a grandchild of the configuring `cmake` (`execute_process(COMMAND cmake -E env ... -- ocx ... TIMEOUT 1)`).
2. On a timeout CMake kills the tree: SIGSTOP the child, run `ps` to find its children, recurse, SIGKILL, and on macOS SIGCONT. A process of the group is stopped while `ps` runs.
3. The killed `cmake -E env` can finish before the killed stand-in does, so the stand-in is briefly an orphan of launchd (pid 1).
4. When that orphan exits, the BSD job-control rule treats its process group as newly orphaned (its parent is in another group of the same session). A group with a stopped member (another case inside its own kill walk) then gets SIGHUP and SIGCONT on every member.
5. Unproven by reading the kernel, proven by the runs above: in the CI step that group is the runner's, so the runner dies with the harness.

**Why a change in the module is not the fix.** A consumer has one configure and one fatal timeout, so no second stopped tree exists.

**Why the harness starts every command in its own session.** `start_new_session=True` (setsid) gives each command a session and a process group of its own. launchd is not in that session, so the rule of step 4 does not apply, and a job-control signal reaches only that command's processes, never ctest, task or the runner. `NEW_SESSION` in `tests/harness.py` is the one place; `tests/run_examples.py` sets the same option on its single call. Windows ignores the option. Nothing in `tests/` signals a process group or relies on children sharing the harness's group.
