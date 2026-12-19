# find_ocx

find_ocx is a CMake module (`ocx.cmake` plus `Findocx.cmake`) that lets a CMake build run pinned, sha256-verified tools through the OCX package manager. Consumers copy the two files from a GitHub release; everything else here is harness, docs site and tooling.

## Purpose

Ship the two module files and the docs site at <https://ocx.sh/integrations/cmake/>. The module drives the `ocx` binary and holds no OCX logic of its own (see `.claude/rules/`).

## Setup

```sh
ocx exec -- task setup
```

Pulls every tool from `ocx.toml`, installs the grim client directories and arms the git hooks. Re-running it is a no-op.

## Verify

```sh
ocx exec -- task verify
```

The same gate CI runs. `ci:*` in `taskfile.yml` call the repo's own tasks (`ci:build` is a no-op: nothing to build).

## Layout

- `ocx.cmake`, `Findocx.cmake`: the shipped module.
- `CMakeLists.txt`, `tests/`: the CTest harness (`task test`).
- `examples/`: example projects (`task test:examples`).
- `site/`: the Starlight docs site (`task site:check`).
- `docs/discovery/`: the documentation plan (`ia-plan.md`) and the 0.3-era research it keeps as evidence only.
- `scripts/`: the dist snapshot tooling (`task dist:update`, `task dist:check`).
- `taskfile.yml`: root tasks; `release:bump-files` stamps `__OCX_MODULE_VERSION`, which must equal the release tag.

## Baseline

This repo follows the [ocx-sh/conventions](https://github.com/ocx-sh/conventions) baseline, rendered by copier (`.copier-answers.yml`).
Template-owned files (`taskfiles/baseline.taskfile.yml`, `.pre-commit-config.yaml`, `cliff.toml`, `renovate.json`, `CLAUDE.md`, `.github/workflows/verify-*.yml`, ...) must never be hand-edited: change ocx-sh/conventions, then run `ocx exec -- task copier:update`. `task baseline:check` fails on drift.
