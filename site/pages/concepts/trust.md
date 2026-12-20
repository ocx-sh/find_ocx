---
title: What is verified
description: The root of trust for each way an ocx binary or a module file arrives, what a mirror and a cache can and cannot change, and what a lock pins.
---
<!-- doc_type: explanation -->

This page explains what find_ocx checks and where each check starts, so you can tell what a mirror or a proxy can change.
Every download of the module rests on a sha256 that is fixed before the bytes arrive.

## The embedded snapshot {#snapshot}

`ocx.cmake` carries a snapshot of the ocx release manifest, with the sha256 of each archive.
A download takes the archive from the URL of the manifest row and checks its sha256 with `file(SHA256)` before it extracts anything.
That sha256 is the security boundary, and it ships inside the file you vendored and review.
A refused download leaves nothing in the cache.

The module never runs `ocx self setup` and never edits `PATH` or a shell profile.
A downloaded binary stays in the module cache.

## A manifest of your own {#custom-manifest}

`OCX_INSTALL_DIST_URL` replaces the snapshot.
A file named `<sha256>.json` is pinned: the module checks its content against the name.
Any other name rests on TLS to its host, and the module warns.
A row for a release that the embedded snapshot knows must carry the same sha256, so a custom manifest cannot contradict the snapshot.

The check ignores a build suffix after a plus sign.
It applies again to the version the downloaded binary reports, because the cache entry is named after that version.
So a custom manifest cannot put its own binary under a known release, where a later configure without the manifest would reuse it.

## A mirror moves bytes {#mirror}

`OCX_INSTALL_MIRROR_URL` replaces the URL of the row and nothing else.
The sha256 of the row still decides what is accepted, so a mirror can serve the bytes and can never alter them.
A mirror must allow anonymous read, because the module sends no credentials.
Authentication controls access to the mirror and never trust in the bytes.

## The handshake and the cache {#handshake}

Every candidate ocx passes a handshake: `ocx --format json version` reports a supported version and the contract numbers the module was written against.
The handshake proves compatibility and not origin.
A binary that you name with `OCX_EXECUTABLE`, find on `PATH` or inherit as a pin is trusted as you chose it.
`OCX_INSTALL_BINARY` with its sha256 is the route that checks a binary you ship yourself.

The cache is a directory of your own account.
An entry records the sha256 it was installed with, and a changed binary is rejected.
Someone who can write the cache can still change both, so keep it writable only by the account that builds.

## Locks pin the packages {#locks}

ocx writes `ocx.lock`, and the module never does.
It pins the digest of each tool for each platform, and ocx refuses a package that does not match.
A refusal of a stale or missing lock keeps a changed `ocx.toml` from running unpinned tools.
`ocx_policy` is the only way to switch verification off, and [its guide](../guides/policy.md) says what that weakens.

## Updating the module {#module update}

`ocx_module_update` reads the `SHA256SUMS` of a release from the same host as the two module files.
That catches a corrupt or partial download, and it rests on TLS to the host.
It does not catch a host that serves a forged pair with a matching `SHA256SUMS`.
[Update the vendored files](../guides/update-vendored.md) shows how to run it.

## Next steps {#next}

- [Download ocx, through a mirror if you need one](../guides/download-ocx.md) for the knobs above.
- [Download errors](../troubleshooting/download-errors.md) for every refusal.
- [Switch verification off on purpose](../guides/policy.md) for the one switch.
