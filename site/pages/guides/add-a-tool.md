---
title: Add or change a pinned tool
description: Add a tool to ocx.toml, refresh ocx.lock and select its group in CMake, so every teammate and CI runner builds with the same copy.
---
<!-- doc_type: how-to -->
<!-- doc_tier: everyday -->

A build needs one more command-line tool, say `shellcheck`, and every machine has a different copy or none.
This page adds the tool to `ocx.toml`, refreshes `ocx.lock` and selects the tool in CMake, so a teammate who pulls the change gets the same copy.

You need a project that already calls `ocx_project`, as in the [tutorial](../tutorial.md).
You also need an ocx 0.7.0 or later on the machine that writes the lock, because the module never writes a lock and never calls `ocx lock`.
Machines that only build need an ocx too, but they never write the lock.

## Add the tool to a group {#edit-toml}

Put a tool every target uses under `[tools]`.
Put a tool that few targets use in its own group, here `lint`.

<!-- snippet: examples/project/ocx.toml -->

The tools under `[tools]` form the group named `default`.
The name on the left of each line is the binding.
Your CMake code names a binding in `TOOLS`.

## Refresh the lock and commit it {#refresh-lock}

Run `ocx lock` in the directory that holds `ocx.toml`.
The lock records the digest of every tool on every platform.
Commit `ocx.toml` and `ocx.lock` together.

If you skip this step, the next configure stops and names the command to run.
The refusal reads `the lock beside <file> is stale: ocx.toml changed after it was locked`.
A project with no lock reads `<file> has no usable ocx.lock`.
Both end in the fix `run: ocx --project <dir> lock`.
The recording shows the stale case and the repair.

<!-- cast: guides-add-a-tool/stale-lock -->

`ocx lock` also asks you to add one line to `.gitattributes`.
Add it, so two branches that each add a tool merge without a conflict in the lock.

```ini
ocx.lock merge=union
```

## Select groups and tools in CMake {#select}

`ocx_project` selects the `default` group unless `GROUPS` lists others.
`GROUPS lint` alone drops the top-level tools, so name `default` next to the groups you add.
`TOOLS` names bindings of the selected groups and filters what the call reports.
It never changes what ocx installs.

<!-- snippet: examples/project/CMakeLists.txt#combined -->

A name that no selected group binds is refused before the build starts.
The message lists the bindings that exist.
A tool of a group you did not select gets the same message, so add the group to `GROUPS`.
The recording shows a misspelled name and the fix.

<!-- cast: guides-add-a-tool/tool-typo -->

A group that `ocx.toml` does not have is refused too.
The message reads `group 'nope' is not in <file>; the known groups are: default, lint`.
[Configure errors](../troubleshooting/configure-errors.md#lock-and-project) quotes each message and its fix.

## What a lock change does to a configure {#reconfigure}

CMake watches `ocx.toml` and `ocx.lock`, so editing either reruns the configure.
An `ocx.lock` that you create later does not exist when CMake last looked, so run the configure by hand once.
No memo of an earlier resolution exists, and every configure asks ocx for the status of the project again.
A machine with no ocx store and a committed lock moves no package at configure.
The first build that runs a tool installs it.

## Next steps {#next-steps}

- [Run tools in a build step or as targets](run-tools.md) to use the new tool in `add_custom_command` or `add_test`.
- [Build offline or frozen](offline-and-frozen.md) to keep a warm store and stop ocx from reaching the network.
- [Tell the module which ocx to use](get-ocx.md) for the ocx that writes your first lock.
