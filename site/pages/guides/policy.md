---
title: Switch verification off on purpose
description: Allow unverified or yanked packages for every ocx call of a configure with ocx_policy, and know what the call does not govern.
---
<!-- doc_type: how-to -->
<!-- doc_tier: integration -->

ocx verifies the signatures of packages, and it refuses a yanked package.
Some builds need to turn one of these off on purpose.
This page does that with `ocx_policy`, which is the only way to reach ocx with those switches.

You need a project that already calls `ocx_project` or `ocx_package`.
Both switches weaken the build, so keep the call next to a comment that says why.

## Call ocx_policy before the commands it should govern {#call}

`ocx_policy(ALLOW_UNVERIFIED)` sets `OCX_NO_VERIFY=1`, which opts out of signature verification.
`ocx_policy(ALLOW_YANKED)` sets `OCX_ALLOW_YANKED=1`, which lets ocx use a yanked package.
The call applies to the commands that follow it, in every directory.

<!-- snippet: examples/policy/CMakeLists.txt#policy -->

The first prefix has no `OCX_NO_VERIFY=1` and unsets any ambient value, and the second carries `OCX_NO_VERIFY=1`.
The example's tests read both prefixes and fail if the entries are wrong.

## Withdraw or narrow it {#withdraw}

A second call replaces the first.
Calling it again with fewer keywords withdraws the others, and calling it with none withdraws both.
A prefix keeps the policy that was in force when its call ran.

## Know what it drops {#ambient}

An ambient `OCX_NO_VERIFY` or `OCX_ALLOW_YANKED` in the environment never reaches ocx through the module.
Without the call, and for each keyword not given, the module removes the variable from the environment of every ocx process these commands start.
A developer cannot switch verification off by exporting a variable, and a CI job cannot either.

## Know what it does not govern {#shims}

A shim that `TARGETS` creates starts ocx with the raw environment of the build.
`ocx_policy()` does not govern it, and an ambient `OCX_NO_VERIFY` or `OCX_ALLOW_YANKED` reaches it.
[Exec form and target form](../concepts/exec-form-and-targets.md#shim) explains when a target is a shim.

## Next steps {#next-steps}

- [Environment and arguments](../concepts/env-and-config.md) lists every variable the module sets on an ocx call.
- [What is verified](../concepts/trust.md) for the roots of trust.
- [Reference for ocx_policy](../reference/commands/ocx_policy.md) for the signature.
