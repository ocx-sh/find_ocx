# Suggested commands

Run every task through `ocx exec -- task <name>`; `task --list` shows all.

- `task setup`: pull every tool from `ocx.toml`, install client directories, arm git hooks. Idempotent.
- `task verify`: the full gate (lint, lock:check, baseline:check, secrets, workflows:lint, ci:test, ci:docs).
- `task test`: harness, the case driver once per CMake leg (3.25, 3.31, 4.4) against the ocx binding and the previous release.
- `task test:examples`: configure, build and test each example on the three CMake versions.
- `task test:binary BINDING=ocx`: print the absolute path of a `[group.test.tools]` binding.
- `task site:check`: build the site, run script tests, layout/anchor/sidebar/cast checks and the docs-quality gate. `task site:lighthouse` needs a browser (CI only on hosts without one).
- `task dist:check` (offline snapshot guards plus CI pins), `task dist:test` (unit tests of the guards), `task dist:update` (bump snapshot, pin and setup-ocx pins in lockstep).
- `task lint`: gersemi, actionlint, zizmor, hawkeye, lychee. On some hosts lychee fails on the ocx.sh certificate; that is environmental.
- `task baseline:check`: template drift. `task lock:check`: ocx.lock current. `task copier:update`: pull template changes.
- `task release:prepare VERSION=x.y.z` (or `BUMP=auto`, which git-cliff resolves; a breaking change bumps the minor while the module is 0.x).

Hosts may wrap commands with `rtk`; use `rtk proxy <cmd>` for unfiltered output.
