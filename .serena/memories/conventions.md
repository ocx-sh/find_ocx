# Conventions that bind

Rule files in `.claude/rules/` (read the one that matches the change):
- `find-ocx-contract.md`: which SDK clauses bind find_ocx (no OCX logic, no shell, version refusal, provisioning, exit-code branching, no retry of ocx calls). `ocx-sdk.md` holds the clause table.
- `dist-snapshot.md`: embedded dist.json snapshot procedure.
- `mirror-auth.md`: mirror downloads assume anonymous read.
- Lore-synced rules: `cmake-build.md` (+ `cmake-build/`), `code-docs.md`, `docs-quality.md`, `cpp-packaging.md`, `typescript-*.md`, `ux-quality.md`. Do not publish lore from this repo.

Invariants:
- The module holds no OCX logic: no reference parsing, no store paths, no platform mapping of packages. It never retries an `ocx` call, never runs `ocx self setup`, never edits PATH or a profile, forces no mode on the caller.
- Refusal format: `find_ocx: <what>. Fix: <one action>.` Quoted as written on the troubleshooting pages; change message and page in the same commit. Branch on exit code and detail slug, never on message text.
- Internal identifiers are `__ocx_`-prefixed; durable state lives in GLOBAL properties.
- Dist snapshot: never edit the embedded JSON or a setup-ocx pin by hand; use `task dist:update`. Rows are only added, `__OCX_PIN_VERSION` moves forward only.
- Release tag `vX.Y.Z` must equal `__OCX_MODULE_VERSION` in `ocx.cmake`; the release ships exactly `Findocx.cmake`, `ocx.cmake`, `SHA256SUMS`.
- Template-owned files are never hand-edited: `taskfiles/baseline.taskfile.yml`, `.pre-commit-config.yaml`, `cliff.toml`, `renovate.json`, `CLAUDE.md`, `.github/workflows/verify-*.yml`. Change ocx-sh/conventions, then `task copier:update`; `task baseline:check` fails on drift.
- Tests: every ocx, shim or launcher a test runs gets an explicit scratch OCX_HOME (and scratch HOME where read); the developer's real store must gain nothing (see `tests/harness.py`).
- Code blocks on pages come from examples or tests via the site's `snippet` directive. Published pages, examples and README never say "canary".
- Lighthouse caps a page at 800 DOM elements and some pages sit near it; split or trim when adding rows.
- Commits: Conventional Commits, plain prose body, no attribution lines.
