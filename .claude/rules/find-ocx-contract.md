# Which SDK clauses bind find_ocx

find_ocx wraps the `ocx` binary from CMake. It is not an SDK and has no generated layer. `ocx-sdk.md` says a gate that cannot run in a language is named in the repository's own rule. This is that rule.

## Binding clauses

| ID | What a reviewer checks |
|---|---|
| SDK-WRAP-01 | No OCX logic of its own: no store path math, no platform mapping of packages, no reference parsing. |
| SDK-SPAWN-01 | No shell. `execute_process` takes argv lists, and the environment comes from `cmake -E env` prefixes. No secret on a command line or in `CMakeCache.txt`. |
| SDK-VER-01 | Refuse before use when the contract differs or the binary is below 0.7.0. A test runs against a 0.6.8 binary. |
| SDK-SURF-01 | The `OCX_INSTALL_*` bootstrap knobs stay apart from the commands that run packages. Session variables pass through unparsed. |
| SDK-PROV-01 | Adopt an existing binary first. Download only when asked. Check sha256, use https only, follow the `OCX_INSTALL_*` grammar. Never run `ocx self setup`, never edit PATH or a profile. A parity test compares the knobs with the `www-setup` list. |
| SDK-ERR-01 | Branch on the exit code and the detail slug, never on the message. |
| SDK-RETRY-01 | The module never retries an `ocx` call. It retries only its own downloads, and only on transport failure. |

## Clauses that do not apply

- SDK-GEN-01: there is no generator. The contract table is hand-written and a test compares it with the bound binary.
- SDK-DEC-01 as a corpus gate: the module reads a few report fields with `string(JSON)` and tolerates unknown properties.
- SDK-IDIOM-01: there is no dependency list.
- SDK-API-01 as an API-diff tool gate: a breaking change is a minor release while the module is 0.x and a major release from 1.0 on, checked by review.

## Lore

The publishing grant in `ocx-sdk.md` ("Keep this rule current") covers SDK repositories only. Do not publish lore from this repository.
