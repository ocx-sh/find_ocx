<!-- doc_type: readme -->

# find_ocx

find_ocx lets a CMake build run pinned, sha256-verified command-line tools such as `jq`, `ninja` or `shellcheck` without installing them.
It is a pair of CMake files that use the [OCX](https://ocx.sh) package manager to run each tool at the digest your `ocx.lock` fixes.

A build that needs `jq` usually says "install jq first" or takes whatever `find_program` finds on the host.
Every machine then runs its own version.
With find_ocx a teammate or a CI runner builds with nothing installed beyond CMake.

## Quick start

You need CMake 3.25 or later, the [`ocx` CLI](https://ocx.sh/install/) 0.7.0 or later once to write the lock file, and network access to the OCX registry or a mirror.

1. Copy `Findocx.cmake` and `ocx.cmake` from the [release assets](https://github.com/ocx-sh/find_ocx/releases) into a `cmake/` directory of your repository.
2. List the tool in `ocx.toml` and run `ocx lock` to write `ocx.lock`.
3. Add the tool to your `CMakeLists.txt`.

```toml
[tools]
jq = "ocx.sh/jqlang/jq:latest"
```

```cmake
cmake_minimum_required(VERSION 3.25...4.4)
project(hello_jq LANGUAGES NONE)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ocx)

ocx_bootstrap()
ocx_project(dev)

add_custom_target(show_jq ALL COMMAND ${dev_RUN} jq --version VERBATIM)
```

Then `cmake -S . -B build && cmake --build build` ends with a line like `jq-1.8.2`.
The configure moves no package, and the first build step that runs `jq` installs it.
The [tutorial](https://ocx.sh/integrations/cmake/tutorial/) walks through this project step by step.

The module downloads ocx itself only when the project asks, with `ocx_bootstrap()` or `-DOCX_BOOTSTRAP=ON`.
With an ocx on `PATH`, the call adopts it and downloads nothing.
The [guide on getting ocx](https://ocx.sh/integrations/cmake/guides/get-ocx/) lists every route.

## Documentation

Guides, concepts, the troubleshooting pages and the command and variable reference are at <https://ocx.sh/integrations/cmake/>.

## Examples

The tested example projects in [`examples/`](examples) show each entry point.

- [`examples/tutorial`](examples/tutorial): the project above
- [`examples/project`](examples/project): groups, `GROUPS` and `TOOLS`, ctest and a lint target
- [`examples/targets`](examples/targets): a tool as an imported target, used from two directories
- [`examples/package`](examples/package): one package without a project file, `ROOT` and `find_program`
- [`examples/find_package`](examples/find_package): `find_package(ocx)` discovery
- [`examples/cross_build`](examples/cross_build): a toolchain file that finds a library of the target platform
- [`examples/policy`](examples/policy): `ocx_policy()` and what it changes in the run prefix
- [`examples/offline`](examples/offline): a preset that builds with no network
- [`examples/toolchain`](examples/toolchain): an unedited project served by a preset and an include file
- [`examples/toolchain_compiler`](examples/toolchain_compiler): a compiler from the toolchain, named in the include file
- [`examples/ci`](examples/ci): a GitHub Actions workflow on three systems

## Testing

The harness is a Python case driver that CTest runs once per CMake binary: 3.25, 3.31 and 4.4.
The examples run through `task test:examples`, and the site builds under `task site:check`.

```sh
ocx exec -- task verify
```

## License

Apache-2.0. See [LICENSE](LICENSE).
