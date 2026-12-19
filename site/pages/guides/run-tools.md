---
title: Run tools in a build step or as targets
description: Run the tools of an ocx project or package from add_custom_command, add_test, execute_process and cmake -P, or as imported targets.
---
<!-- doc_type: how-to -->
<!-- doc_tier: everyday -->

This page runs a pinned tool from the places a CMake build runs commands.
It covers the run form, which every call sets, and the target form, which you ask for with `TARGETS`.
Read [run form and target form](../concepts/run-form-and-targets.md) to choose between them.

You need a project with an `ocx.toml` and its `ocx.lock`, as in the [tutorial](../tutorial.md), or a package identifier for `ocx_package`.

## Use the run prefix {#run-prefix}

Every `ocx_project` and `ocx_package` call sets `<name>_RUN`.
It is a command prefix, and the tool name follows it.
Configure moves no package bytes, so the first build that runs a tool installs it.

<!-- snippet: examples/project/CMakeLists.txt#groups -->

The same prefix works in `add_custom_target`, `add_test` and `execute_process`.
It also works under `cmake -P`, with `FILE` naming the project.

<!-- snippet: examples/project/CMakeLists.txt#combined -->

`ocx_package` gives the same prefix for packages named by identifier, with no project file.

<!-- snippet: examples/package/CMakeLists.txt#run -->

## Pass options to ocx {#options}

`EXEC_OPTIONS` adds flags of `ocx exec` (or `ocx package exec`) to the prefix of one call.
Use `--pinned` or `--clean`, for example.

`LAZY_MODE` becomes `--lazy-mode <mode>`, and without it the module passes nothing.
The `lint` call above uses `LAZY_MODE always`, so only the package that runs downloads.
The module validates neither option, and ocx rejects a bad value when the tool runs.
[When packages install](../concepts/lazy-vs-eager.md) says who chooses the mode.

## Reach a prefix from another directory {#get-run}

`<name>_RUN` is a variable of the directory that made the call.
A subdirectory inherits it.
A sibling directory, a parent directory and the caller of a function that made the call do not see it.
`ocx_get_run(<out-var> <name>)` reads the prefix anywhere, even in a function body.

<!-- doc-norun: a fragment that needs ocx_project(dev) called in another directory -->

```cmake-norun
function(add_jq_check name)
  ocx_get_run(run dev)
  add_custom_target(${name} ALL COMMAND ${run} jq --version VERBATIM)
endfunction()
```

<!-- /doc-norun -->

The prefix also lives in the global property `OCX_RUN_<name>`.
The property is global, so when two directories call the same `<name>` the last call wins for `ocx_get_run`.
An unknown `<name>` is refused with `no command prefix named '<name>'`.
Give each project its own name, such as `dev` and `lint`.

## Use imported targets {#targets}

`TARGETS` creates the imported executable `<name>::<tool>` for each tool.
The target runs the file directly, so any command that takes a target can use it.
`TOOLS` filters which names become targets and never what ocx installs.

<!-- snippet: examples/targets/CMakeLists.txt#targets -->

The target is global.
A subdirectory uses it with no call of its own.

<!-- snippet: examples/targets/sub/CMakeLists.txt#reuse -->

`TARGETS` installs the tools at configure.
A second call with the same `<name>` that finds a different file for a tool is refused.
Use a distinct `<name>` for each project or package set.

## Next steps {#next-steps}

- [Run form and target form](../concepts/run-form-and-targets.md) for the cost and the limits of each form.
- [Make find_package see a package](find-package.md) for content a build searches instead of runs.
- [Switch verification off on purpose](policy.md) for the one command that changes what ocx verifies.
