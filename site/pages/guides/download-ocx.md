---
title: Download ocx, through a mirror if you need one
description: Let a project download ocx on request, serve the release from a mirror or a custom manifest, trust a CA bundle, and cache the binary.
---
<!-- doc_type: how-to -->
<!-- doc_tier: integration -->

A machine has no ocx, and the project may fetch one.
This page asks for the download, points it at an internal mirror or manifest, adds a CA bundle and keeps the binary between runs.
The module downloads ocx only when the project asks, and it never downloads a tool or a package.

You need a build machine that reaches the release host, a mirror of it, or a manifest of your own.
Machines that already have an ocx need none of this: see [tell the module which ocx to use](get-ocx.md).

## Ask for the download {#ask}

Call `ocx_bootstrap()` in the project, or pass `-DOCX_BOOTSTRAP=ON` to the configure.
The module adopts an ocx it finds first, and downloads only when no other source passes.
`OCX_BOOTSTRAP=OFF` forbids the download even when the project calls `ocx_bootstrap()`, which suits machines that must never fetch.
Any other value is refused.

<!-- snippet: examples/tutorial/CMakeLists.txt#full -->

`VERSION` or `OCX_INSTALL_VERSION` picks the release, and the module pins one release of its own when you name none.
`TRIPLE` names the release target of a download instead of the host's, for example `x86_64-unknown-linux-musl`.
The host default is `<arch>-unknown-linux-musl` on Linux, `<arch>-apple-darwin` on macOS and `<arch>-pc-windows-gnullvm` on Windows.
`FORCE` or `OCX_INSTALL_FORCE=1` skips the inherited pin, `PATH` and the cache, and replaces the cache entry.
A second `ocx_bootstrap` call with a different `VERSION` is refused unless it carries `FORCE`.

## Serve the release from a mirror {#mirror}

`OCX_INSTALL_MIRROR_URL` is a base URL that serves `<tag>/<filename>` of every release, in place of the URL in the manifest row.
The sha256 of the manifest row still decides what is accepted, so a mirror can move the bytes and never alter them.
The URL is `https` only and holds no `@`.
The mirror must allow anonymous read, because the module sends no credentials.
A mirror locked down later fails like a network error.

<!-- doc-norun: the 0.7.0 download is recorded at release, the mirror host is yours to name -->

```bash-norun
cmake -S . -B build -DOCX_BOOTSTRAP=ON -DOCX_INSTALL_MIRROR_URL=https://mirror.example/ocx
```

<!-- /doc-norun -->

## Use a manifest of your own {#manifest}

`OCX_INSTALL_DIST_URL` replaces the manifest that is embedded in the module.
It is `https` only with no `@`, at most 1 MiB and schema 1.

A download without a requested version then takes the `latest` entry of that manifest.
Name the file `<sha256>.json`, with the 64-digit sha256 of its content, to pin it.
Any other name is checked by TLS alone, and the module warns: `the manifest <url> is checked by TLS alone. Name it <sha256>.json to pin its content`.
A row for a release that the embedded manifest knows must carry the same sha256, or the download is refused.

## Trust an internal CA {#ca-bundle}

`OCX_INSTALL_CA_BUNDLE` is a PEM file of CA certificates for the TLS checks of the download.
A value that is no file is refused.
Unless `OCX_EXTRA_CA_CERTS` is set, every later ocx call gets the same file under that name, so ocx trusts it too.
Pass `-DOCX_EXTRA_CA_CERTS=` (defined and empty) to forward nothing.

## Keep the binary between runs {#cache}

A download lands in the module's cache, once per machine, and every build tree reuses it.
`OCX_BOOTSTRAP_CACHE` moves the cache root.
It must be an absolute path with no semicolon.
The default is `%LOCALAPPDATA%` on Windows, `~/Library/Caches` on macOS, and `$XDG_CACHE_HOME` or `~/.cache` elsewhere, with `find_ocx/v1` below it.
In CI, cache that directory, or install ocx once per runner with [your CI](ci.md).

A download makes up to three attempts and waits 1 s, then 2 s, after a refused connection, a timeout or HTTP 408, 429 or 5xx.
A redirect to plain `http`, or to any scheme but `https`, refuses the transfer.
Every refusal of the download path is in [Download errors](../troubleshooting/download-errors.md).

## Next steps {#next-steps}

- [What is verified](../concepts/trust.md) for the roots of trust of each route.
- [Reproduce the build in CI](ci.md) to install one ocx per runner instead.
- [Tell the module which ocx to use](get-ocx.md) for the routes that download nothing.
