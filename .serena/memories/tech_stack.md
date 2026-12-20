# Tech stack

- Module: CMake script (`ocx.cmake`, `Findocx.cmake`), floor CMake 3.25. Formatted with gersemi (pinned in `taskfile.yml`).
- Tests: Python driver under CTest (Ninja generator), a C stand-in for ocx. Python runs through `uv`.
- Site: Astro Starlight, pnpm, Node scripts in `site/scripts/`, Lighthouse via Playwright Chromium.
- Dev toolchain comes from OCX itself: `ocx.toml` and `ocx.lock` (both tracked) bind task, cmake, ninja, uv, lint tools, docs tooling. Groups: default, build, lint, test, docs, release. The `test` group holds binaries to resolve, never to compose; resolve one with `task test:binary BINDING=<name>`.
- The ocx under test is a pre-release binding in `[group.test.tools]` of `ocx.toml` until stable 0.7.0 lands; read the pin there, not here.
- Template: ocx-sh/conventions baseline, rendered by copier (`.copier-answers.yml`).
- Serena language servers (`.serena/project.yml`): python, typescript. No CMake server exists.
