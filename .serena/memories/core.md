# find_ocx - Core

CMake module that lets a CMake build run pinned, sha256-verified tools through the `ocx` binary (OCX package manager). Two shipped files: `ocx.cmake` (the whole module; the rst block at its top is the public API doc) and `Findocx.cmake` (`find_package(ocx)` front end). Consumers copy them from a GitHub release. Everything else in the repo is harness, docs site and tooling. Site: ocx.sh/integrations/cmake/. Supports ocx 0.7.0 or later and CMake 3.25 or later only.

## Layout

- `ocx.cmake`, `Findocx.cmake`: the module. `ocx.cmake` embeds a dist.json snapshot between BEGIN/END OCX DIST SNAPSHOT markers.
- `CMakeLists.txt`, `tests/`: CTest harness. `tests/run.py` is a Python case driver run once per CMake binary (3.25, 3.31, 4.4); `tests/cases_*.py` hold the cases, `tests/harness.py` the helpers, `tests/ocxfake.c` a compiled stand-in that plays a fake ocx on every OS. `tests/PORT.md` maps cases to the scratch suite they came from. Variable contract: comment block at the top of `CMakeLists.txt`.
- `examples/`: example projects, run by `tests/run_examples.py`.
- `site/`: Starlight docs site. Pages in `site/pages/`, ported with `site/scripts/port-docs.mjs`; docs gate `site/scripts/docs-gate.mjs`; casts in `site/casts/`.
- `scripts/`: dist snapshot tooling (`update_dist.py` and its tests).
- `taskfile.yml` (root tasks) and `taskfiles/baseline.taskfile.yml` (template-owned).
- `docs/discovery/`: documentation plan (`ia-plan.md`) and 0.3-era research, evidence only.
- `.claude/rules/`: binding rules, see `mem:conventions`.
- `.agents/research/ocx-0.7-contract.md`: measured facts about ocx 0.7 and CMake on three OSes.

## Pointers

- Commands a contributor runs: `mem:suggested_commands`.
- Rules that bind a change: `mem:conventions`.
- What to run before calling a task done: `mem:task_completion`.
- Toolchain and language servers: `mem:tech_stack`.
- Serena has no CMake language server; read `.cmake` files with plain file reads and pattern search.
