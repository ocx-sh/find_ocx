---
title: Tell the module which ocx to use
description: Point a configure at an ocx you already have, read which binary it picked, and find ocx with find_package without downloading anything.
---
<!-- doc_type: how-to -->
<!-- doc_tier: everyday -->

Your developers and runners already have the `ocx` CLI, and you want every configure to use it.
This page lists every way to hand the module an ocx without a download, shows how to read which one ran, and covers `find_package(ocx)`.
[Download ocx](download-ocx.md) covers the one route that fetches a binary.

You need ocx 0.7.0 or later.
The [install page](https://ocx.sh/install/) lists the ways to get it.

## Read the discovery order {#order}

The module takes the first source that passes.
Every candidate must pass a handshake: `ocx --format json version` exits 0 and reports a supported version and contract.

1. `OCX_EXECUTABLE`, an absolute path.
2. `OCX_INSTALL_BINARY` with `OCX_INSTALL_BINARY_SHA256`.
3. `OCX_BINARY_PIN` from the environment, which every ocx process sets for its children.
4. The first `ocx` in an absolute `PATH` entry that passes.
5. The module's own cache, highest version first.
6. A download, only when the project asks.

A source that you set and that fails the handshake is a configure error.
The exceptions are `PATH` and the cache, where the module skips a rejected candidate and lists it in the final error.
A `.bat` or `.cmd` file is refused in every row.

## Name the binary with OCX_EXECUTABLE {#executable}

Pass `-DOCX_EXECUTABLE=/opt/ocx/bin/ocx` or export the variable.
A rejected value stops the configure with no fallback.
The message reads `OCX_EXECUTABLE=<path> was rejected: <reason>`, and its fix names `cmake -UOCX_EXECUTABLE`.
A `-D` value stays in `CMakeCache.txt`, so a stale path from an earlier build tree needs `cmake -UOCX_EXECUTABLE` or `--fresh`.

## Hand over a binary with its hash {#binary}

`OCX_INSTALL_BINARY` is an absolute path, and `OCX_INSTALL_BINARY_SHA256` is its lowercase sha256.
Set both or neither.
The module copies the file into its cache, checks the copy against the hash and runs the copy.
A different hash is refused, so a binary you ship with your build tooling cannot change unnoticed.

## Inherit the pin of an outer ocx {#pin}

A configure started under `ocx exec` finds that ocx through `OCX_BINARY_PIN`, after the two rows above.
When the pin fails the handshake, the refusal ends `The pin is inherited from an outer ocx`.
Its fixes are `-DOCX_EXECUTABLE=<ocx>`, which outranks the pin, or `unset OCX_BINARY_PIN`.
Both are in [Configure errors](../troubleshooting/configure-errors.md#finding-ocx).

## Let PATH and the cache answer {#path}

With nothing set, the first passing `ocx` in an absolute `PATH` entry wins.
A relative `PATH` entry is ignored.
The cache holds binaries that an earlier download or `OCX_INSTALL_BINARY` left, and a release outranks its own prerelease.
When nothing passes and no download is permitted, the refusal lists every rejected candidate with its reason.
Its fix reads `add ocx_bootstrap() to the project, or pass -DOCX_BOOTSTRAP=ON, or set OCX_EXECUTABLE`.

## Require a version {#version}

`OCX_INSTALL_VERSION` is a requirement on every row.
`0.7.0` must equal the version of the binary without its prerelease suffix, and the full version string is accepted too.
A candidate that does not match is rejected with `is not the requested <version>`.
`latest` and `latest_next` can only be met by a download.

## Read which ocx ran {#which}

`ocx_bootstrap()` and `find_package(ocx)` set `ocx_EXECUTABLE`, `ocx_VERSION`, `ocx_VERSION_FULL` and `ocx_SOURCE`.
`ocx_SOURCE` is `explicit`, `binary`, `pin`, `path`, `cache` or `download`, one per row above.
`find_package(ocx)` also defines the imported target `ocx::ocx`.
Point `CMAKE_MODULE_PATH` at the directory with your vendored `Findocx.cmake` first.

<!-- snippet: examples/find_package/CMakeLists.txt#find-ocx -->

`find_package(ocx)` downloads nothing by default.
With nothing found, `REQUIRED` fails and a plain or `QUIET` call does not.
Add `-DOCX_BOOTSTRAP=ON` to permit the download here too.
The recording configures the example without ocx, then with ocx on `PATH`, and prints the source it found.

<!-- cast: guides-get-ocx/find-package-ocx -->

## Write the first lock with a downloaded ocx {#first-lock}

The module never writes a lock.
A machine with no ocx writes its first lock with the binary that a download leaves in the cache.
Print where the binary is, ask for the download, and run `ocx lock` with that path.

<!-- doc-norun: the 0.7.0 download is recorded at release, these are the lines the recording will type -->

```cmake-norun
ocx_bootstrap()
message(STATUS "ocx ${ocx_VERSION} at ${ocx_EXECUTABLE} (${ocx_SOURCE})")
ocx_project(dev)
```

<!-- /doc-norun -->

The first configure prints the status line with the source `download`, then stops because the project has no lock.
Run the printed path with `lock`, and configure again.
The second configure finds the same binary in the cache, source `cache`.

<!-- doc-norun: the 0.7.0 download is recorded at release, <path> is the path of the status line -->

```bash-norun
cmake -S . -B build
<path> lock
cmake -S . -B build
```

<!-- /doc-norun -->

## Next steps {#next-steps}

- [Download ocx, through a mirror if you need one](download-ocx.md) when no machine has an ocx yet.
- [Three entry points](../concepts/entry-points.md) compares the commands, `find_package(ocx)` and the include file.
- [Configure errors](../troubleshooting/configure-errors.md) for every refusal named above.
