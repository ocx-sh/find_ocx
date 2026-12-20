---
title: Download errors
description: Every refusal of the download path of find_ocx, from the URL checks to the archive checks, with its cause and the fix it names.
---
<!-- doc_type: troubleshooting -->

The module downloads ocx only when the project asks, with `ocx_bootstrap()` or `OCX_BOOTSTRAP=ON`.
Each refusal here stops the download, and a refused download leaves nothing in the cache.
The messages read `find_ocx: <what>. Fix: <action>.`
A discovery failure is in [Configure errors](configure-errors.md), and the setup of a mirror is in [Download ocx](../guides/download-ocx.md).

## Error: a URL or a manifest is refused {#urls-and-manifests}

This issue occurs when `OCX_INSTALL_DIST_URL`, `OCX_INSTALL_MIRROR_URL` or the manifest they name fails a check before any archive is fetched.
The checks run in the order of the table.

| Message (`<what>`) | Cause | Fix |
|---|---|---|
| `<name> <url> is not an https URL` | The URL uses another scheme, such as `http://`. | `use an https:// URL; plain http is never used` |
| `<name> <url> is not an https URL` for a `file://` URL of 0.4 | `OCX_INSTALL_DIST_URL` or `OCX_INSTALL_MIRROR_URL` names a local file. | `a file:// URL was removed: for a local ocx set OCX_INSTALL_BINARY to its absolute path and OCX_INSTALL_BINARY_SHA256 to its sha256, or serve the files over https` |
| `<name> <url> holds a character that a URL should not carry` | A space or a control character. | `percent-encode it` |
| `<name> <url> carries credentials in the URL` | The URL holds `user:password@`. A mirror must allow anonymous read. | `remove the user and password; a mirror must allow anonymous read` |
| `<name> has no host` | The URL is `https://` and a path only. | `give a URL such as https://host/path` |
| `the manifest <url> is larger than 1 MiB` | The manifest carries more than releases. | `serve a manifest that lists releases only` |
| `the manifest (<label>) is not valid JSON of schema 1` | The file is no `dist.json`. | `use a dist.json as setup.ocx.sh serves it` |
| `the manifest (<label>) has no latest release` | `latest` or `latest_next` was asked and the manifest has no such entry. | `ask for an exact X.Y.Z, or use a manifest that sets latest` |
| `the manifest (<label>) lists no ocx <version> for <target>` | The release has no row for the host target. | `ask for a version it lists, or pass TRIPLE for another target` |
| `the manifest row for ocx <version> has no 64-digit lowercase sha256` | A malformed row. | `fix the manifest` |
| `the manifest row for ocx <version> has a <field> that is not one path segment` | The filename or tag holds a slash. | `fix the manifest` |
| `the manifest row for ocx <version> names an archive that is not .tar.gz, .tar.xz or .zip` | An unsupported archive type. | `fix the manifest` |
| `the manifest <url> lists ocx <version> for <target> with sha256 <a>, the embedded snapshot with <b>` | A custom manifest contradicts the snapshot for a release the snapshot knows, with or without a build suffix. The same refusal reads `the ocx downloaded from <url> reports version <v>, which the embedded snapshot lists ...` when the binary reports a release that the snapshot knows. | `use a manifest that carries the published sha256 of every release the snapshot knows` |
| `the manifest row for ocx <version> has no url` | A row without `url` and no mirror set. | `fix the manifest, or set OCX_INSTALL_MIRROR_URL` |

## Error: the version is below the floor {#below-floor}

This issue occurs when the version to download is lower than 0.7.0, the lowest ocx the module drives.
The default download refuses until the snapshot embedded in your copy of the module lists a release at or above the floor.

| Message (`<what>`) | Cause | Fix |
|---|---|---|
| `ocx <version> is below 0.7.0, the oldest ocx this module drives, so it is not downloaded` | The requested or default version is too old. | `use a route that works today: set OCX_EXECUTABLE, or put ocx 0.7.0 or newer on PATH, or set OCX_INSTALL_BINARY with OCX_INSTALL_BINARY_SHA256, or point OCX_INSTALL_DIST_URL at a manifest that lists 0.7.0 or newer` |
| `the version <v> has no X.Y.Z core` | `OCX_INSTALL_VERSION` is no version. | `ask for a version such as 0.7.0` |
| `the version to download is not a version` | The manifest names a malformed version. | `use a manifest or OCX_INSTALL_VERSION that gives X.Y.Z` |

## Error: the transfer fails or the bytes do not match {#transfer}

This issue occurs when the server is unreachable or answers with an error.
It also occurs when the server redirects to a scheme other than https, or serves bytes with another sha256 than the row.
A mirror that requires credentials looks like the first row, because the module sends none.

| Message (`<what>`) | Cause | Fix |
|---|---|---|
| `could not download <what> <url> (HTTP <code>, <n> attempt(s))` | An HTTP error, such as 401 or 403 from a locked-down mirror, or 404 for a missing path. Codes 408, 429 and 5xx are tried three times, with waits of 1 s and 2 s. | `check the URL and the network, or set OCX_EXECUTABLE to an ocx you already have`, and check that the mirror allows anonymous read |
| `could not download <what> <url> (curl error <n>, <reason>, <n> attempt(s))` | A network error. A refused connection and a timeout are tried three times. | The same fix. |
| `could not download ... (curl error 60, ...)` | The certificate of the server is not trusted. | `set OCX_INSTALL_CA_BUNDLE to the CA bundle that signed the server certificate` |
| `the download of <what> <url> was redirected to plain http`, or to `ftp` or another scheme | The server redirects to `http://`, `ftp://` or any scheme but https. | `fix the server or mirror so that it redirects to https only` |
| `<what> <url> has sha256 <actual>, not the <expected> that was expected` | The bytes differ from the row, or from the name of a `<sha256>.json` manifest. | `use the original file; a mirror must serve the exact bytes of the release, and a changed byte is refused` |

## Error: the archive is refused {#archive}

This issue occurs when the archive passes its sha256 and then fails a check on its contents.
The module extracts nothing until it has listed every member.

| Message (`<what>`) | Cause | Fix |
|---|---|---|
| `could not list the archive <url> (<rc>)` | The file is damaged or no tar or zip. | `check the manifest row; the archive is damaged or not a tar or zip` |
| `the archive <url> has a member name with a semicolon` | A name that a CMake list would split. | `use the official release archive` |
| `the archive <url> holds a member that is not a plain file or directory` | A link or a device. | `use the official release archive; nothing was extracted` |
| `the archive <url> holds an absolute member` | A path that starts at the root. | `use the official release archive; nothing was extracted` |
| `the archive <url> holds a member with a '..' segment` | A path that leaves the staging directory. | `use the official release archive; nothing was extracted` |
| `the archive <url> holds neither <nested> nor <exe>` | The archive is no ocx release. | `check the manifest row; the archive is not an ocx release` |
| `the ocx binary in <url> is a symbolic link` or `is not a regular file` | The binary is not a plain file. | `use the official release archive; nothing was installed` |
| `the ocx downloaded from <url> was rejected: <reason>` | The extracted binary failed the handshake, for example for its version. | `check that the manifest row for ocx <version> points at that release; nothing was installed` |
| `could not lock the ocx cache <dir> (<reason>)` | Another process holds the cache lock, or the directory is not writable. | Wait for the other process, or set `OCX_BOOTSTRAP_CACHE` to a writable directory. |
