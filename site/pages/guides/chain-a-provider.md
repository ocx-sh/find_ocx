---
title: Keep your own dependency provider
description: Register a dependency provider of your own after ocx_dependency_provider, and hand the names that ocx serves to ocx_provide_dependency.
---
<!-- doc_type: how-to -->
<!-- doc_tier: integration -->

A project serves some packages with a dependency provider of its own, and ocx should serve the rest.
CMake allows one provider per configure, and a later registration replaces the earlier one.
This page chains your provider to the one of ocx, so each serves its own names.

You need the include file and the preset of [Provide tools and packages before project()](toolchain-include.md).

## Register ocx first, your provider second {#order}

Call `ocx_dependency_provider` first.
Register your own provider afterwards, so yours is the one CMake calls.
For each name that you do not serve yourself, your provider calls `ocx_provide_dependency(<served> <method> <name>)`.
It sets `<served>` to true when ocx serves that name, and it sets `<name>_ROOT`.
Your provider then runs `find_package(<name> ... BYPASS_PROVIDER)` itself, in its own scope, because a function would lose the variables `find_package` sets.

<!-- snippet: examples/toolchain/cmake/chained_preamble.cmake#chained -->

The example's `Greeting` package has no binding, so only the in-house provider answers it.
Every other name reaches ocx through the call.
The second preset of the example lists this include file.

## Know the refusals {#refusals}

- `ocx_provide_dependency()` before `ocx_dependency_provider` is refused: `ocx_provide_dependency() has no groups to serve`.
- A second `ocx_dependency_provider` call is refused: `ocx_dependency_provider() was already called in this configure`.
- A binding whose rows are missing or deferred is refused with the fix, as in the plain provider.

[Configure errors](../troubleshooting/configure-errors.md#include-file) lists them with the rest of the include-file refusals.

## Next steps {#next-steps}

- [Provide tools and packages before project()](toolchain-include.md) for the single-provider setup.
- [Entry points](../concepts/entry-points.md) for how the include file differs from the commands.
- [Reference for ocx_provide_dependency](../reference/commands/ocx_provide_dependency.md) for the signature.
