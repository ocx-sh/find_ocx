# Memory Maintenance

- Progressive discovery: agents see memory names, read `mem:core` first; it references the rest.
- References use backticks and a `mem:` prefix. The referring text says when to read the target and what it holds.
- Dense agent notes: invariants and terse bullets. Point at files, never copy them.
- Add or update only stable, non-obvious conventions that save rediscovery.
- Do not add: quick-read facts, generic CMake or Python knowledge, one-off task notes, line numbers, version stamps or counts that go stale (test counts, canary build stamps, line counts).
- Name no person and no home directory path.
- Rename through Serena's rename tool so references follow. `serena memories check` from the project root reports stale references.
