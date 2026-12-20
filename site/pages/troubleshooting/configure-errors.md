---
title: Configure errors
description: Every refusal of find_ocx at configure time, keyed by the message text, with its cause and the fix it names.
---
<!-- doc_type: troubleshooting -->

A refusal of the module reads `find_ocx: <what>. Fix: <one action>.` and stops the configure.
CMake wraps long lines, so a message may span several lines on your screen.
Each entry below groups the messages of one area.
Find the text you see in the first column of its table.
A failing ocx call is covered in [Exit codes](exit-codes.md), and a refused download in [Download errors](download-errors.md).

## Error: no usable ocx is found or a source is rejected {#finding-ocx}

This issue occurs when the discovery of ocx finds no binary that passes the handshake, or when a source you set fails it.
The [discovery order](../guides/get-ocx.md#order) says which source is read first.

| Message (`<what>`) | Cause | Fix |
|---|---|---|
| `no usable ocx found, nothing on PATH or in the cache` | No source passes and no download is permitted. On the include-file route the fix names the include file instead of the project. | `add ocx_bootstrap() to the project, or pass -DOCX_BOOTSTRAP=ON, or set OCX_EXECUTABLE` |
| `no usable ocx found, rejected:` followed by `- <path>: <reason>` lines | A `PATH` or cache candidate failed. The reason says why, such as `not ocx JSON`, `ocx <version> is below 0.7.0` or `contract <key> is <got>, find_ocx needs <want>`. | The same fix, or put an ocx 0.7.0 or newer on `PATH`. |
| `no usable ocx found ...` under `OCX_BOOTSTRAP=OFF` | The download is forbidden. | `set OCX_EXECUTABLE or put ocx 0.7.0 or newer on PATH, because OCX_BOOTSTRAP=OFF forbids the download` |
| `OCX_EXECUTABLE=<path> was rejected: <reason>` | The explicit path fails and has no fallback. A cached `-D` value from an earlier tree is the usual cause. | `point OCX_EXECUTABLE at a working ocx 0.7.0 or newer, or drop it (cmake -UOCX_EXECUTABLE clears a cached value, unset OCX_EXECUTABLE the environment's)` |
| `OCX_BINARY_PIN=<path> was rejected: <reason>. The pin is inherited from an outer ocx` | The configure runs under an ocx that exports its own binary, and that binary fails. | `pass -DOCX_EXECUTABLE=<ocx>, which outranks the pin, or run unset OCX_BINARY_PIN` |
| `OCX_INSTALL_BINARY=<path> was rejected: <reason>` or `... is a .bat script, not a binary` | The binary fails the handshake or is a `.bat` or `.cmd` file. | `pass an ocx 0.7.0 or newer`, or `point it at the ocx executable` |
| `OCX_INSTALL_BINARY and OCX_INSTALL_BINARY_SHA256 must be set together` | One of the pair is missing. | `set both, or neither` |
| `sha256 of <path> is <actual>, not the <given> given` | The hash does not match the file. | `pass the sha256 of the file you trust` |
| `the requested version '<v>' is not a version` | `OCX_INSTALL_VERSION` is no `X.Y.Z`, `latest` or `latest_next`. | `use X.Y.Z, latest or latest_next` |
| `OCX_BOOTSTRAP is '<v>', which is neither ON nor OFF` | Any other value. | `set OCX_BOOTSTRAP to ON or OFF, or unset it` |

## Error: the lock, the project file or an ocx call is refused {#lock-and-project}

This issue occurs when the lock is stale or missing, when a group or tool is unknown, or when an ocx call fails.
The module checks the lock before it uses it.
The recordings of [Add or change a pinned tool](../guides/add-a-tool.md#refresh-lock) show the stale lock and its repair.

| Message (`<what>`) | Cause | Fix |
|---|---|---|
| `the lock beside <file> is stale: ocx.toml changed after it was locked` | `ocx.toml` changed after `ocx.lock`. | `run: ocx --project <dir> lock` |
| `<file> has no usable ocx.lock` | No lock sits beside the file, or ocx cannot use it. | `run: ocx --project <dir> lock` |
| `there is no project file at <path>` | `FILE` or the default `ocx.toml` does not exist. | `create it, or pass FILE <ocx.toml or its directory>` |
| `group '<g>' is not in <file>; the known groups are: <list>` | `GROUPS` names a group the project lacks. | `name one of the known groups in GROUPS, or add the group to ocx.toml` |
| `tool '<t>' is no binding of group <g> in <file>; the known bindings are: <list>` | `TOOLS` names a tool that no selected group binds. A tool of another group gives the same text. | `name a binding in TOOLS, or add the tool to ocx.toml` |
| `ocx printed no status report` or `ocx printed no EnvVars report` | A root flag in `OCX_ARGS`, such as `--quiet`, silenced the report. | `run the same ocx command by hand and check its output, and drop any root flag in OCX_ARGS that silences it, such as --quiet` |
| `ocx <word> exited <code> (<detail>): <message>` | An ocx call failed. The message is ocx's own text. | Per code, see [Exit codes](exit-codes.md). |
| `ocx <word> did not finish: <rc> (limit <n> s)` | The call passed its limit of 120 s for `status` or 1800 s for `env`. | `run the configure again, or run the same ocx command by hand to see where it stops` |
| `<what> contains a semicolon: <value>`, or a generator expression in its place | The prefix is a CMake list, so a `;` splits it, and CMake would evaluate a `$<` in the build command. | `use a value without ';', the command prefix is a CMake list` |
| `ocx_project: the argument after <word> is empty`, or the name is empty | A variable passed to the call is unset. | `set the variable that holds it before the call, or drop that argument` |

## Error: a call, a package or a target is refused {#packages-and-targets}

This issue occurs when a command gets wrong arguments, when a package has no content at configure, or when two targets collide.
The same text with `ocx_package` in place of `ocx_project` applies to a package call.

| Message (`<what>`) | Cause | Fix |
|---|---|---|
| `ocx_project: expected exactly one name before the keywords, got: <words>` | The name is missing, or a 0.4 form such as `NAME` or `BINS` was used. A name that is a keyword of the command is refused as `the name '<word>' is a keyword of the command`. | `use ocx_project(<name> [FILE f] [GROUPS g...] [TOOLS t...] [TARGETS] [LAZY_MODE m] [EXEC_OPTIONS o...])`, see [Move from 0.4 to 1.0](../guides/migrate-1-0.md) |
| `ocx_package: expected exactly one name before the keywords, got: <words>` | The same for packages. | `use ocx_package(<name> PACKAGES <id>... [TOOLS t...] [TARGETS] [ROOT] [PLATFORM p] [LAZY_MODE m] [EXEC_OPTIONS o...])` |
| `ocx_project: '<name>' is not a usable name` | The name has other characters, or it is `ocx`. | `use letters, digits and '_', and not 'ocx', which the bootstrap owns` |
| `ocx_package(<name>): PACKAGES is missing` | No identifier follows, or one starts with `-` and ocx would read it as an option. | `list at least one package identifier after PACKAGES`, and put options in `EXEC_OPTIONS` |
| `<command>: missing value for <keyword>` | A keyword has no value. | `give each keyword a value` |
| `ocx_package(<name>): PLATFORM has no use without ROOT` | Foreign content is not runnable. | `add ROOT, or drop PLATFORM` |
| `ocx_package(<name>): TOOLS filters targets, and there are none` | `TOOLS` without `TARGETS`. | `add TARGETS, or drop TOOLS` |
| `<name>: the package is deferred, its PATH row <path> does not exist yet` | A lazy choice left the package uninstalled, and `ROOT` or a prefix needs it. | `pass LAZY_MODE never on this call, or set the package's own lazy mode to never, so that ocx installs the package` |
| `tool '<t>' of <name> was not found in the reported PATH rows; the reported tools are: <list>` | `TOOLS` with `TARGETS` names an executable that ocx did not report. | `name a tool ocx reports in TOOLS, or drop TOOLS` |
| `tool '<t>' cannot be a target name` | The executable name holds characters that a target name cannot hold. | `leave it out of TOOLS and run it through <name>_RUN` |
| `target <name>::<tool> is already bound to <a>, and this call found <b>` | A second call with the same `<name>` found another file. | `use a distinct <name> for each project or package set` |
| `no command prefix named '<name>'` | `ocx_get_run` names a prefix that no call set. | `call ocx_project(<name> ...) or ocx_package(<name> ...) first` |
| `ocx_project: TARGETS needs a project, there are no targets under cmake -P` or `ocx_package(<name>): TARGETS and ROOT need a project, they have no meaning under cmake -P` | `TARGETS` or `ROOT` in a script: the first message is for a project, the second for a package. | `drop them and run tools through <name>_RUN` |
| `... was removed ...` or `the CMake variable <name> is no longer read` | A keyword, a variable or a result of 0.4 that 1.0 dropped. | The fix of the message, quoted in [Removed names](removed-names.md). |

## Error: an include-file command or a second copy is refused {#include-file}

This issue occurs when `ocx_toolchain` or `ocx_dependency_provider` runs where it may not, when the provider order is wrong, or when two copies of the module meet.
The commands before `project()` are described in [Provide tools and packages before project()](../guides/toolchain-include.md).

| Message (`<what>`) | Cause | Fix |
|---|---|---|
| `<command>() was called outside the first project() call, where only a top-level include file runs` | The call sits in `CMakeLists.txt` or a subdirectory. | `call it in a file listed in CMAKE_PROJECT_TOP_LEVEL_INCLUDES (a preset's cacheVariables or -D), not in a CMakeLists.txt` |
| `<command>() ran inside a try_compile project` | The include file is on `CMAKE_TRY_COMPILE_PLATFORM_VARIABLES`. | `remove CMAKE_PROJECT_TOP_LEVEL_INCLUDES from CMAKE_TRY_COMPILE_PLATFORM_VARIABLES` |
| `<command>() needs a project, it has no meaning under cmake -P` | A script called the command. | `call it in a top-level include file that CMAKE_PROJECT_TOP_LEVEL_INCLUDES lists, in a configure` |
| `<command>: GROUPS is missing` | The groups are required. | `name the groups of the project file to use, for example <command>(GROUPS default)` |
| `ocx_toolchain() was already called in this configure`, and the same for ocx_dependency_provider | A second call. | `call it once, with every group in GROUPS` |
| `ocx_provide_dependency() has no groups to serve` | Your provider calls it before `ocx_dependency_provider`. | `call ocx_dependency_provider(GROUPS <group>...) first, in the top-level include file` |
| `find_package(<X>): ocx reported no PATH or CMAKE_PREFIX_PATH row for the binding <X>` | The package of the binding has no such row. | `give the package of <X> such a row, or leave its group out of GROUPS so that CMake searches for <X> itself` |
| `two copies of ocx.cmake with different versions are loaded: <v1> from <file1> and <v2> from <file2>`, then `Fix: vendor one copy and point CMAKE_MODULE_PATH at it` | Another vendored copy at another path has another version. | Keep one copy of the two files, and point `CMAKE_MODULE_PATH` at it. |
