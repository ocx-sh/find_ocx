# Task completion

Before calling work done, run through `ocx exec -- task <name>`:

- Module or test change: `test`, then `test:examples`.
- Page or rst-block change: `site:check` (the rst block of `ocx.cmake` feeds the site). Mind the DOM and size budgets on near-cap pages.
- Dist snapshot, pin or CI pin change: `dist:check` and `dist:test`.
- Any change: `lint` and `baseline:check`, `lock:check` after touching `ocx.toml`. `verify` runs the whole set.
- Format `.cmake` files with gersemi (`task lint` checks it).
- Host without a browser: Lighthouse only runs in CI. Windows and macOS results come from the pull request's CI.
- Never weaken a guard or a test assertion to get green.
