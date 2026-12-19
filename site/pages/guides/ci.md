---
title: Reproduce the build in CI
description: Run the same ocx and the same locked tools on Linux, macOS and Windows CI runners as on a laptop, and prove the build works offline.
---
<!-- doc_type: how-to -->
<!-- doc_tier: integration -->

A build passes on your laptop and fails on a CI runner because the two machines carry different tool versions.
This page sets up a CI job that runs one ocx per runner and the tools that `ocx.lock` fixes, on Linux, macOS and Windows.
The job fails at configure time when the lock is stale or missing.

It assumes a project that already calls `ocx_project` or `ocx_package`, as in the [tutorial](../tutorial.md).

## Install one ocx per runner {#same-ocx}

Install ocx 0.7.0 or later on every runner before the configure, for example with the `ocx-sh/setup-ocx` action.
The module adopts an ocx on `PATH`, so the build downloads no second copy.
Without that step, call `ocx_bootstrap()` in the project and [let the module download ocx](download-ocx.md).
The tool versions come from `ocx.lock`, not from the CLI, so all three runners get the same digests.

## Cache the store, keyed by the lock {#cache}

The ocx store holds installed packages.
It is `~/.ocx` unless `OCX_HOME` names another directory.
Point `OCX_HOME` into the workspace and restore that directory with your CI cache, keyed on `ocx.lock`.
A changed lock then produces a fresh store, and an unchanged lock skips every download.

## Let the build install the tools {#install}

The module never runs `ocx pull`, and a configure moves no package bytes.
The first build step that runs a tool installs it.
Use `TARGETS`, which installs at configure, when you want a failed download to stop the configure.
Run `ocx pull` yourself before the build, if you want the download as a step of its own.

## Prove the build works offline {#offline}

Configure a second, empty build directory with `OCX_ARGS="--offline;--frozen"` after the first build.
It succeeds only if the warm store holds everything the build needs, so a hidden download shows up as a failed job.
[Build offline or frozen](offline-and-frozen.md) explains the flags.

## Put it together {#workflow}

This GitHub Actions workflow applies the steps on three operating systems.

<!-- snippet: examples/ci/github-actions.yml#workflow -->

The workflow pins checkout and setup-ocx to commit SHAs, because a tag can move.
The job token is read-only and checkout does not persist it.
The configure fails on a CMake author warning.
The test run fails when it finds no tests, and it cuts off a hung test after 300 seconds.
The same flags work in any CI system, because they are plain CMake and environment settings.

A runner that cannot reach the registry gets an ocx failure.
Exit 75 is marked transient, so run the job again.
The module never retries an ocx call, and [exit codes](../troubleshooting/exit-codes.md) lists what it maps.

## Next steps {#next-steps}

- [Build offline or frozen](offline-and-frozen.md) for the flags of the second configure.
- [Download ocx, through a mirror if you need one](download-ocx.md) for runners behind a firewall.
- [Add or change a pinned tool](add-a-tool.md) for the lock that the cache key reads.
