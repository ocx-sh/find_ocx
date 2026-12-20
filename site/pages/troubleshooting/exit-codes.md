---
title: Exit codes
description: The exit codes of ocx that a find_ocx configure maps to a fix, which codes can also come from a tool, and what the module never retries.
---
<!-- doc_type: troubleshooting -->

When an ocx call fails at configure time, the module stops and prints the message of ocx with a fix.
The first line reads `find_ocx: ocx <word> exited <code> (<detail>): <message>. Fix: <action>.`
`<word>` is the ocx subcommand, and `<detail>` is the slug that ocx puts in its error report.
The module branches on the exit code and the slug, never on the message text.
A failure of discovery or of the download is in [Configure errors](configure-errors.md) and [Download errors](download-errors.md).

## Error: ocx exited with a code the module maps {#mapped}

This issue occurs when `ocx status`, `ocx env` or another configure-time call exits non-zero and the code or the slug has a specific fix.

| Exit | Detail | Printed fix |
|---|---|---|
| 78 | `lock_missing` | `run: ocx --project <dir> lock` |
| 65 | `lock_stale` | `run: ocx --project <dir> lock` |
| 75 | any | `run the configure again, ocx says the failure is transient`, and the line carries `(transient, run again)` |
| 79 | `package_not_found` | `check the package identifier, and when OCX_ARGS holds --offline, run ocx pull while online or drop --offline` |
| 74 | starts with `extra_ca_` | `ocx cannot read the CA bundle in OCX_EXTRA_CA_CERTS, the file may be over its size cap; pass -DOCX_EXTRA_CA_CERTS= ...` |

A 74 with an `extra_ca_` slug comes from a bundle that ocx cannot read.
Pass an empty `-DOCX_EXTRA_CA_CERTS=` so that the module forwards no bundle from `OCX_INSTALL_CA_BUNDLE`, or point it at a smaller bundle.
A lock error is the common case, and [Add or change a pinned tool](../guides/add-a-tool.md#refresh-lock) shows the repair.

## Error: ocx exited with another code {#other}

This issue occurs when the code or slug has no entry above, for example a registry error or a refused package.
The module prints the message that ocx gives and the fix `fix the cause ocx names above, then configure again`.
Read the message of ocx, because it names the cause.

The module never retries an ocx call, including exit 75.
Run the configure again yourself.
A download of the module's own files is the one thing it retries, as [Download errors](download-errors.md#transfer) says.

## Error: a build step fails with a code that collides {#collisions}

This issue occurs when a tool that runs through `<name>_EXEC` at build time exits with 64, 65, 78 or 79.
Those are also ocx codes, so the same number can mean that ocx failed or that the tool did.
The module does not see build-time failures, so it prints no fix for them.

- Exit 65 with a `command_not_found` slug in the output means ocx found no such command in the environment. Check the tool name in `ocx.toml` and in the `TOOLS` list.
- Exit 79 from a cold store under `--offline` means a package is not installed. Warm the store first, as [Build offline or frozen](../guides/offline-and-frozen.md) says.
- A code with no ocx message above it belongs to the tool.
