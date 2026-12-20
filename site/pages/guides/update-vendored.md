---
title: Update the vendored files
description: Replace ocx.cmake and Findocx.cmake with a released find_ocx version using cmake -P, and know what the update verifies.
---
<!-- doc_type: how-to -->
<!-- doc_tier: everyday -->

You copied `ocx.cmake` and `Findocx.cmake` into your repository, and a find_ocx release with a higher version exists.
This page replaces both files with `ocx_module_update`, which checks each download against the `SHA256SUMS` of the release.

You need network access to GitHub or to a mirror of the release downloads, and a writable directory for the two files.

## Run the update {#run}

Run the module file as a script.
Without a tag it asks the GitHub releases API for the most recent release.

<!-- doc-norun: it rewrites the vendored files from a release, tests/cases_selfupdate.py runs it against a local server -->

```bash-norun
cmake -P cmake/ocx.cmake
```

<!-- /doc-norun -->

Name a tag to install a specific release.
The `v` is optional.

<!-- doc-norun: it rewrites the vendored files from a release, tests/cases_selfupdate.py runs it against a local server -->

```bash-norun
cmake -DOCX_MODULE_UPDATE_VERSION=vX.Y.Z -P cmake/ocx.cmake
```

<!-- /doc-norun -->

The command prints one line and then moves both files into place.

```log
find_ocx: <old> -> <new> (<tag>)
```

`include(ocx)` alone sends no request and writes nothing.
A configure that calls `ocx_module_update()` stops, because the command runs in script mode only.
The refusal reads `ocx_module_update rewrites the module files and runs in script mode only`.
Review the diff and commit the two files.

## Update through a mirror {#mirror}

`OCX_MODULE_UPDATE_URL` is a base URL that serves `<tag>/SHA256SUMS`, `<tag>/ocx.cmake` and `<tag>/Findocx.cmake`.
It replaces the GitHub release downloads.
A mirror does not serve the releases API, so the variable requires `OCX_MODULE_UPDATE_VERSION`.
The URL is `https` only and holds no `@`, and the mirror must allow anonymous read.
`OCX_INSTALL_CA_BUNDLE` applies to these downloads too.

<!-- doc-norun: the mirror host is yours to name -->

```bash-norun
cmake -DOCX_MODULE_UPDATE_URL=https://mirror.example/find_ocx -DOCX_MODULE_UPDATE_VERSION=vX.Y.Z -P cmake/ocx.cmake
```

<!-- /doc-norun -->

## What the update verifies {#trust}

The update reads `SHA256SUMS` strictly: exactly one line each for `ocx.cmake` and `Findocx.cmake`, in `sha256sum` format.

It downloads both files into `.ocx-module-update-tmp` beside `ocx.cmake` and checks each sha256 right after its download.
The `SHA256SUMS` file comes from the same host as the files, so the update rests on TLS to that host.
It catches a corrupt or partial download.
It does not catch a host that serves a forged pair with a matching `SHA256SUMS`.
[What is verified](../concepts/trust.md#module update) compares this with the trust of an ocx download.

A release whose module version is lower than the running one is refused.
Naming it with `OCX_MODULE_UPDATE_VERSION` is the only way to install an older version.

## Rollback and leftovers {#rollback}

A failed update leaves the old pair as it was.
When the second move fails, the first file is put back.
If that rollback fails too, the old files stay in `.ocx-module-update-tmp` as `old-<name>`, and the message says so.
A refused update removes the directory, an interrupted run can leave it, and the next run wipes it.

A directory without `Findocx.cmake` is updated for `ocx.cmake` alone.
The path of `ocx.cmake` must hold no semicolon, and the command writes only in that directory.
Keep one copy of each file per build.
A second copy of `ocx.cmake` at another version stops the configure.

## Next steps {#next-steps}

- [Move from 0.4 to 0.5](migrate-0-5.md) when the update crosses the 0.5 release.
- [Configure errors](../troubleshooting/configure-errors.md#include-file) for the two-copies refusal.
- [Variables](../reference/variables.md#ocx_module_update_version) for `OCX_MODULE_UPDATE_VERSION` and `OCX_MODULE_UPDATE_URL`.
