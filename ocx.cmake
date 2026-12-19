# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

#[=[.rst:
ocx
---

Overview
^^^^^^^^

CMake support for `OCX <https://ocx.sh>`_, the OCI-backed package manager.
The module finds or provisions the ``ocx`` binary and hands all package work to it.
It needs ocx 0.7.0 or newer and holds no OCX logic of its own.

Vendor ``ocx.cmake`` together with ``Findocx.cmake`` into your project, for example into ``cmake/``.
``include(ocx)`` defines commands and has no side effect.
The binary is resolved by the first command that needs it.

.. code-block:: cmake

  include(ocx)
  ocx_bootstrap()
  message(STATUS "ocx ${ocx_VERSION} at ${ocx_EXECUTABLE} (${ocx_SOURCE})")

Find the CLI
^^^^^^^^^^^^

Every candidate must pass a handshake: ``ocx --format json version`` exits 0, reports a version of 0.7.0 or newer, and reports the contract numbers this module was written against.
The module takes the first source that passes.
A source that is set but rejected is a configure error, except ``PATH`` and the cache, where a rejected candidate is skipped and listed in the final error.

1. :variable:`OCX_EXECUTABLE`
2. :variable:`OCX_INSTALL_BINARY` with :variable:`OCX_INSTALL_BINARY_SHA256`
3. ``OCX_BINARY_PIN`` from the environment, which every ocx process sets for its children
4. the first ``ocx`` in an absolute ``PATH`` entry that passes
5. the module's own cache, newest version first
6. a download, only when permitted

Row 5 ranks a release above its own prerelease.
A ``.bat`` or ``.cmd`` file is refused in every row.
A download checks the sha256 of the archive with ``file(SHA256)`` between download and use, not with ``EXPECTED_HASH``: ``EXPECTED_HASH`` marks the whole configure failed after a retried 5xx.
The manifest row, or a ``<sha256>.json`` name, is the trust root.
Resolved state lives in global properties and never in ``CMakeCache.txt``.

Variables
^^^^^^^^^

A CMake variable wins over the environment variable of the same name.
An empty value counts as unset.

.. variable:: OCX_EXECUTABLE

  Absolute path of the ocx binary to use.
  A rejected value is an error with no fallback.
  A stale cached value from an older build tree is cleared with ``cmake -UOCX_EXECUTABLE``.

.. variable:: OCX_INSTALL_BINARY
.. variable:: OCX_INSTALL_BINARY_SHA256

  An absolute path and the lowercase sha256 of an ocx binary.
  Set both or neither.
  The module copies the file into its cache, checks the copy against the hash, and runs the copy.

.. variable:: OCX_INSTALL_VERSION

  A requirement on every row.
  ``X.Y.Z`` must equal the version of the binary without its prerelease suffix.
  ``latest`` and ``latest_next`` can only be met by a download.

.. variable:: OCX_BOOTSTRAP

  ``ON`` permits a download, ``OFF`` forbids it even when :command:`ocx_bootstrap` is called.
  Any other value is an error.

.. variable:: OCX_BOOTSTRAP_CACHE

  Cache root.
  The default is ``%LOCALAPPDATA%`` on Windows, ``~/Library/Caches`` on macOS, else ``$XDG_CACHE_HOME`` or ``~/.cache``.
  The module keeps its files in ``find_ocx/v1`` below the root.
  It must be an absolute path without a semicolon.

.. variable:: OCX_INSTALL_DIST_URL

  Manifest to download from instead of the snapshot embedded in this module.
  ``https`` only, and no user name or password: the value is refused when it holds an ``@``.
  Name the file ``<sha256>.json`` to pin its content; any other name is checked by TLS alone and warns.

.. variable:: OCX_INSTALL_MIRROR_URL

  Base URL that serves ``<tag>/<filename>`` of every release, in place of the URL in the manifest row.
  The sha256 of the manifest row still decides what is accepted, so a mirror can move the bytes and never alter them.
  ``https`` only, no ``@``.
  The mirror must allow anonymous read: the module sends no credentials, and a mirror locked down later fails like a network error.

.. variable:: OCX_INSTALL_CA_BUNDLE

  PEM file of CA certificates for the TLS checks of a download.
  Unless ``OCX_EXTRA_CA_CERTS`` is set, every ocx call gets it as ``OCX_EXTRA_CA_CERTS``.

.. variable:: OCX_INSTALL_FORCE

  ``1``, ``true`` or ``yes`` replaces a cache entry instead of reusing it.

.. command:: ocx_bootstrap

  Resolves ocx now and permits a download.

  .. signature::
    ocx_bootstrap([VERSION <version>] [TRIPLE <target-triple>] [FORCE])
    :target: ocx_bootstrap
    :break: verbatim

  ``VERSION``
    Same as :variable:`OCX_INSTALL_VERSION`, and it wins over it.

  ``TRIPLE``
    Target of a download instead of the host's.

  ``FORCE``
    Skip rows 3 to 5.

  Sets ``ocx_EXECUTABLE``, ``ocx_VERSION`` (``X.Y.Z``), ``ocx_VERSION_FULL`` and ``ocx_SOURCE`` (``explicit``, ``binary``, ``pin``, ``path``, ``cache`` or ``download``) in the caller's scope.
  In a project it also creates the imported target ``ocx::ocx``.
  Under ``cmake -P`` it creates no target.
#]=]

if(CMAKE_VERSION VERSION_LESS 3.25)
  message(FATAL_ERROR "find_ocx: ocx.cmake requires CMake >= 3.25; this is CMake ${CMAKE_VERSION}")
endif()

include_guard(GLOBAL)

# Function definitions capture the policy settings of their definition
# point: pin them to this module's baseline so includers that never ran
# cmake_minimum_required (script mode, exotic embeddings) get identical
# behavior. Balanced by cmake_policy(POP) after the last definition.
cmake_policy(PUSH)
cmake_policy(VERSION 3.25...4.4)

set(__OCX_MODULE_VERSION "0.4.0")

# include_guard(GLOBAL) is keyed on the file path, so a second vendored copy
# would run in full and silently win. Record the first copy; a second copy
# at another path with another version is a configure error.
get_filename_component(__ocx_this_file "${CMAKE_CURRENT_LIST_FILE}" REALPATH)
get_property(__ocx_loaded GLOBAL PROPERTY __OCX_MODULE_FILE SET)
if(__ocx_loaded)
  get_property(__ocx_loaded_file GLOBAL PROPERTY __OCX_MODULE_FILE)
  get_property(__ocx_loaded_version GLOBAL PROPERTY __OCX_MODULE_VERSION)
  if(
    NOT __ocx_loaded_file STREQUAL __ocx_this_file
    AND NOT __ocx_loaded_version STREQUAL __OCX_MODULE_VERSION
  )
    message(
      FATAL_ERROR
      "find_ocx: two copies of ocx.cmake with different versions are loaded: "
      "${__ocx_loaded_version} from ${__ocx_loaded_file} and "
      "${__OCX_MODULE_VERSION} from ${__ocx_this_file}\n"
      "hint: vendor one copy and point CMAKE_MODULE_PATH at it"
    )
  endif()
else()
  set_property(GLOBAL PROPERTY __OCX_MODULE_FILE "${__ocx_this_file}")
  set_property(GLOBAL PROPERTY __OCX_MODULE_VERSION "${__OCX_MODULE_VERSION}")
endif()
unset(__ocx_this_file)
unset(__ocx_loaded)
unset(__ocx_loaded_file)
unset(__ocx_loaded_version)

# Version the download step picks from the snapshot below. Bumped only by
# scripts/update_dist.py, together with the snapshot and the CI pins.
set(__OCX_PIN_VERSION "0.6.6")

# gersemi: off
# --- BEGIN OCX DIST SNAPSHOT (generated by scripts/update_dist.py - do not edit) ---
set(__OCX_DIST_JSON [=[
{
  "schema": 1,
  "latest": {"version":"0.6.6","channel":"stable"},
  "latest_next": null,
  "releases": [
    {"version":"0.6.6","channel":"stable","tag":"v0.6.6","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"8eca498ee22f6683b2d341439f4793c3d739062e594d64fc67143d18557dcff6","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.6/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.6.6","channel":"stable","tag":"v0.6.6","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"1a048b08065ee366866ff2ae07d99f0de55e46595e35a8ae9705033c8a832afe","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.6/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.6.6","channel":"stable","tag":"v0.6.6","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"3c3d69da8fb22a0c74921c781cebff88db201fbe7ac9145ad423c4521476c447","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.6/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.6","channel":"stable","tag":"v0.6.6","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"1fff47d126da3873b49e00062510bd92c003a70eec9deef9d711c7370fa51a0d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.6/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.6","channel":"stable","tag":"v0.6.6","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"2d6fe7b1a7a2cc4420c3a1b4cd5b171c8d368e761104e0c3b6c164ce123552f7","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.6/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.6.6","channel":"stable","tag":"v0.6.6","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"19c1f861bd47fde185d16e07b8192a4cab2d0c1f97f2728327e7b20b8829c7c4","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.6/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.6.6","channel":"stable","tag":"v0.6.6","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"4425c847d2859d8c46502d3bc31561f6b1b3482ca3558286266afc27243f0e87","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.6/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.6","channel":"stable","tag":"v0.6.6","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"e5bc1b5b023588237564139e3220d4eff95187be7ca26673fe24bd35c3d4d182","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.6/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.5","channel":"stable","tag":"v0.6.5","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"270634b7d62067abbfed35331c29ee7b62db6b76e8f307bf5cd14b24c2297ce1","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.5/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.6.5","channel":"stable","tag":"v0.6.5","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"f36ea85695e9a546484fc1da5a7cc15b7ab7229fe4f5873b70381fee05901bcd","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.5/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.6.5","channel":"stable","tag":"v0.6.5","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"51d71a0465f699a3d2c7da6ef95d77314f77c16c35b978135de7e2a66a7c80e4","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.5/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.5","channel":"stable","tag":"v0.6.5","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"9b68d825a5e212877bda7f09f8987cbdced2f5e8361e84eebeb90ea541fb3f25","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.5/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.5","channel":"stable","tag":"v0.6.5","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"29e83c3b328acfcc78804517043778802ba2bcbf5b6ea6e8cd060f63adc0dda9","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.5/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.6.5","channel":"stable","tag":"v0.6.5","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"4cacead7e411929b0a3e655e150ca66323748674ba4d8546745e6638197d3e0a","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.5/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.6.5","channel":"stable","tag":"v0.6.5","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"f8b30fbfb1adec2c9281ed40960d562fcd9d51d39b06b8f65775b9de29505d14","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.5/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.5","channel":"stable","tag":"v0.6.5","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"bb4d306debca428fdc326ec587047c7efc3f3a2262b06eacfdaca46fa75a4dac","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.5/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.4","channel":"stable","tag":"v0.6.4","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"3e02302384813fb83158a148b3a441e6c9b8962ac281b6bd0f992b0cfd619109","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.4/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.6.4","channel":"stable","tag":"v0.6.4","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"cad09738310fa03238400c15a92922b1ad57129051c58fd155975f65798961cc","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.4/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.6.4","channel":"stable","tag":"v0.6.4","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"830b36177ebfd178cc9d71fe2c9fe12cd59f4b7cf45022677c27d6833eddd1d1","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.4/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.4","channel":"stable","tag":"v0.6.4","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"049a4df4a19c3f96d43fd797bd7b2fb3e056b43d9792d82078c34d8cbcedf606","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.4/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.4","channel":"stable","tag":"v0.6.4","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"81d33fa07aeb81a94d066fab026eeb74150727f998f61563151b1d4765ee90de","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.4/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.6.4","channel":"stable","tag":"v0.6.4","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"5ca96a1a697847fa4a5c04627d493b599dcf5d502118962d34b7cd09076a328e","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.4/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.6.4","channel":"stable","tag":"v0.6.4","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"5d82d97fac63a51896f32039c142dd2f1f99e00435c2ef526430b359acdd210e","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.4/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.4","channel":"stable","tag":"v0.6.4","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"b1499a9484f4ef3a156afe9fd0cd06c0eafc16bc16e483f4d9fb160b619369ad","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.4/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.3","channel":"stable","tag":"v0.6.3","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"c81ad35e4de88215ff2cc2439f5d10a24ed7ff9e24f7e65e640e8a5251a8ee62","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.3/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.6.3","channel":"stable","tag":"v0.6.3","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"e5788818f534496cdb325b0f93bbcf02179d757b38be44592c349998ba3589e1","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.3/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.6.3","channel":"stable","tag":"v0.6.3","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"dac7a578865a1659b6c8040bd79322bd30bce6577b23f9973dec9fc6022d5dda","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.3/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.3","channel":"stable","tag":"v0.6.3","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"ed3bea53f040e774d6b526852171f519c9a9553581e5839cb632ac66e0a29d89","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.3/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.3","channel":"stable","tag":"v0.6.3","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"69f28ee872da2b1bb606118bf5ba327fc4a613cc29830af5ce919c768141fd19","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.3/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.6.3","channel":"stable","tag":"v0.6.3","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"8fc92d97a4090a5a4b990e10019008c70b5dd09eb8eb9e99bad5deedb3750278","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.3/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.6.3","channel":"stable","tag":"v0.6.3","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"85ff0ea3046128f793344a1c4fde57b4444459844f28cd34651d0ddab17f7692","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.3/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.3","channel":"stable","tag":"v0.6.3","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"fa44d6b0f272e082ba166e30c3a9958f47a8510149c988e68dfa06b6d2acc70c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.3/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.2","channel":"stable","tag":"v0.6.2","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"7fd1dbcd62bbe301bd5fb9e2daaa8aee42c3a2233ca706fe679398aef7d92ca0","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.2/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.6.2","channel":"stable","tag":"v0.6.2","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"caf932dad7c08549df48093400391544cbf72220209a57014da438a7eb95f989","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.2/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.6.2","channel":"stable","tag":"v0.6.2","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"5a180faec59c3ddbd29ec5b6683d495298dfde8121b44e880d6b6a5fd422850d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.2/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.2","channel":"stable","tag":"v0.6.2","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"8b84c746b341d1d97b6ffd5ccdd9fb70d2c0bffc06101b0727faa5e028091aa7","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.2/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.2","channel":"stable","tag":"v0.6.2","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"9b906851f2fa310728325c6987520aa75a49921a18f8d5da5e5180dbdc304b32","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.2/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.6.2","channel":"stable","tag":"v0.6.2","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"05379915bd5b10d39ec15ec253f600809d222c472d13e7e2b231711448040324","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.2/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.6.2","channel":"stable","tag":"v0.6.2","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"cbef6c1e44d9ef7b1a74e4d5dc8a5613296ac11ebdfeac32d2251b0d32c084b2","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.2/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.2","channel":"stable","tag":"v0.6.2","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"33ffef16272bbae6a4d96f4163524f38a549d920b6e6d0a67e2d8a21714ef164","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.2/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.1","channel":"stable","tag":"v0.6.1","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"359674f32c57ccafc0856901e0fa6ae9ce39af09aab9aa29f4b981034f8d7261","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.1/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.6.1","channel":"stable","tag":"v0.6.1","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"929d76cfe78d6dc33519cc17f3569fce99fc1f8fc443c54062e5a6e05277d567","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.1/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.6.1","channel":"stable","tag":"v0.6.1","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"3d41fcd46bf03f5d1018b01da2fb81338682d29ff4b3070e2b5cedb6f73f1ebe","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.1/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.1","channel":"stable","tag":"v0.6.1","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"dc54556c26d762fcf3933989c165cc051c14355302253fab17464a54e0fe3c0d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.1/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.1","channel":"stable","tag":"v0.6.1","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"8ac83edb722ed8fd36d7223896fd9999e8d5208fa155f5cc056b836ff24dcc0a","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.1/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.6.1","channel":"stable","tag":"v0.6.1","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"00a1e3fda8ffcce748db45a593072a97714e75477497e262fb355e30b70114cc","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.1/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.6.1","channel":"stable","tag":"v0.6.1","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"dac58e7ceb87c9f4c8c0880d39adca9e866ab4edea99de29fb4ea338cb859f97","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.1/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.1","channel":"stable","tag":"v0.6.1","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"b970173d7705583bee63b35f32470d56be0199dfac0cccae1f5258c436ccf991","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.1/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.0","channel":"stable","tag":"v0.6.0","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"e48ad96a09762943abfb0fa66f388ac62eef8071f70c55654f3e7c9735580eae","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.0/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.6.0","channel":"stable","tag":"v0.6.0","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"635d48eee02085e039f199ae28ad8573de9dcb7d2e27c99a1d10fcc0611ae7e6","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.0/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.6.0","channel":"stable","tag":"v0.6.0","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"0805a218fee7ad060bc5ffa8bcc20e9bff87881c686b1b42873c302586c51a94","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.0/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.0","channel":"stable","tag":"v0.6.0","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"e8e4d7da3672a635fbd65b74c26af70856f1f444159603898cb90d95ddd33c5c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.0/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.6.0","channel":"stable","tag":"v0.6.0","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"8d587b04f4628519ef95111a92cdf757918aa54218b7be68b781ee85fa8313f8","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.0/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.6.0","channel":"stable","tag":"v0.6.0","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"d21d11180f294b3e2127864d0d5c2eaf7d2ef023c0ac47577b1c94f2ba86f87b","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.0/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.6.0","channel":"stable","tag":"v0.6.0","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"852b31caf71a07e2e84397c05c1016b3fed9388bae5da7b9c4651f7f41e7a3f4","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.0/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.6.0","channel":"stable","tag":"v0.6.0","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"b23eeec96e8ed1f057e24c2d6acb5eac07b0c25427349beb8582204b1b37f0ca","url":"https://github.com/ocx-sh/ocx/releases/download/v0.6.0/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.8","channel":"stable","tag":"v0.5.8","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"584c5aeaeeec22acfa8143eb341edbe2f110007c931036badb86d0472a2ebf81","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.8/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.5.8","channel":"stable","tag":"v0.5.8","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"48ec2e5fb65148641fa2c021e26956e92f8ddfa20ee6411f90e8780f2e1a6774","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.8/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.5.8","channel":"stable","tag":"v0.5.8","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"2e6cc2ab4b740d70a9e62c179a41b6e9436cffddc3449e80ea191103cb884071","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.8/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.8","channel":"stable","tag":"v0.5.8","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"5a7a3e8c600d81d930f377d6f195c1ec59a451f27a7e2c3826bfe8a2c00ab63d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.8/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.8","channel":"stable","tag":"v0.5.8","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"f354984a7346c7b718619ef85248e44d1c87fdfcc334303f6a188be0c892193c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.8/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.5.8","channel":"stable","tag":"v0.5.8","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"47c360a0531de99a7f0df7baf63cfd9e0c58b52f664e7303f522edb9a489c096","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.8/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.5.8","channel":"stable","tag":"v0.5.8","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"55f3a3ed63703e0f5edf4e73e4715fbe73808bf0396d1d69e08e7af83eb5b059","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.8/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.8","channel":"stable","tag":"v0.5.8","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"240c7d21945c5de53c84197f2eed325eb4751e5eecdf73a977a612ee1f8e52f8","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.8/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.7","channel":"stable","tag":"v0.5.7","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"277f0ddd6a32ce239fc7586ce7882f2d2e814687cb9ed3254450f612378630c9","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.7/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.5.7","channel":"stable","tag":"v0.5.7","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"38a70cf6eb6b4f7e42e8342afe097e76eaf3dbfbbb80b3940d0264ec7c2cb6c9","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.7/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.5.7","channel":"stable","tag":"v0.5.7","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"f55b99339f9420b2a31a882787fb901a9850bd7ec571d57926ff45d2efa27981","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.7/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.7","channel":"stable","tag":"v0.5.7","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"e34e3b496dad35c1c098764650bfc927c98bcbeb23d95a955f02f0b0201bd96b","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.7/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.7","channel":"stable","tag":"v0.5.7","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"e13c2acf57c8369c9697295ab22398e193b7cdfdcdab93e9ee6b875b8ff05132","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.7/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.5.7","channel":"stable","tag":"v0.5.7","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"ce623da3b04103f037a618190cc762b1a541741954f0ee9a0c11e8e71c61c620","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.7/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.5.7","channel":"stable","tag":"v0.5.7","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"13267ea53db9e228c179269773ecd238efdb059a65e969fa51f3f7011308b24d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.7/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.7","channel":"stable","tag":"v0.5.7","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"9db306ae2ae7a1641fd41bb42f149ba0d3b8a1b02d485f2dace11755f829f88a","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.7/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.6","channel":"stable","tag":"v0.5.6","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"97816072f5313354413e46a96fc5f2d179630fa46fed5f52abf92f05a5e5d69b","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.6/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.5.6","channel":"stable","tag":"v0.5.6","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"60707e409984039ac7ec8d441b315c66b31b264b1628f8a0a65d8d98d1b5cc03","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.6/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.5.6","channel":"stable","tag":"v0.5.6","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"6d49020c5dd130e7cf4e9506441a3e27b3a6ffe79a7cb77a59e9acd6af47ea3e","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.6/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.6","channel":"stable","tag":"v0.5.6","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"4c216f41661edbb7d67f93d075d99b8510f3b820861fb42635dc64e961c95dce","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.6/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.6","channel":"stable","tag":"v0.5.6","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"1c723532a322372fa55c0b5ac6e2894fdff3c1222c2f0370d7e77eaa4f3bb2f0","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.6/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.5.6","channel":"stable","tag":"v0.5.6","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"6af777ac0195959e88fe0539c1439fa3f7b506d2f472023c8b35c4ba4a7a2e30","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.6/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.5.6","channel":"stable","tag":"v0.5.6","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"f87c83ddcc78807bf629ce3d4a02e2e815672483765c1469a4345a30a84bfbfa","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.6/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.6","channel":"stable","tag":"v0.5.6","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"0e2f930e25a041d16c080a40387d455bfe7da0e5d8c54db42b4793fe5dd9ad34","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.6/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.5","channel":"stable","tag":"v0.5.5","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"69e9ea7423186e87ef6d5597d05661da0b548fe99742e5dfec4aa5515aa3345c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.5/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.5.5","channel":"stable","tag":"v0.5.5","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"4442e6475e8c47ef936a040a223dd0671e5ba6df023f1e3d475286c80131ba07","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.5/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.5.5","channel":"stable","tag":"v0.5.5","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"3acb44c57b5e00291af46b96240557acc0f88c51343de3af50719eab2f9a8ade","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.5/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.5","channel":"stable","tag":"v0.5.5","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"5d8b3c141dab4eb0e4e0e259f9bdd9ce950ae775a3d83c4541f20f07069783ec","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.5/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.5","channel":"stable","tag":"v0.5.5","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"1d8cbbea55d180b49b98e526cc1252de84bfd867e782d9de2f64005e481474b6","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.5/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.5.5","channel":"stable","tag":"v0.5.5","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"5affef0f4cea70de94cb4e6bcd6e26600cd1458cc36ddc369c13d6cc8f97e185","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.5/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.5.5","channel":"stable","tag":"v0.5.5","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"10d9b4262f56003ab24c56b998069394f02d6a52c7e251dc7491b781a5a2778f","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.5/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.5","channel":"stable","tag":"v0.5.5","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"f0c5538c18fbb8c8d3e8c7149325420651fd5da65dd9c7cc1f552883b598d0cd","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.5/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.4","channel":"stable","tag":"v0.5.4","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"bdad6a3f596da5bad915e3c2de3b9d4d16c02fbff8864c3aac78f05c0f806d65","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.4/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.5.4","channel":"stable","tag":"v0.5.4","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"cdeb933c57db2c669d47a178ffce9c6db8ffef5edb941df802e0d552f6e754b5","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.4/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.5.4","channel":"stable","tag":"v0.5.4","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"d240d9ee0b8618225ca1641badc42b342fc3f5ddd2afb1c9739f3483312c089d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.4/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.4","channel":"stable","tag":"v0.5.4","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"7fdae5d8f5ea1ceb5f935e30f9ea6c1aaf2e2168cecc2781ec81a0e76fe05329","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.4/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.4","channel":"stable","tag":"v0.5.4","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"89a34f517ffbfe24b1db273691d9359470ed41a463c21d6d0c7f2914cb408552","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.4/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.5.4","channel":"stable","tag":"v0.5.4","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"da31fe2a733902abe92c2e2abd0b2090054ad938914d526674920c23d8eee14d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.4/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.5.4","channel":"stable","tag":"v0.5.4","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"807756334c00117637250bbfefaa8762f7a14b3f080f70e1ba027fb7b191caed","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.4/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.4","channel":"stable","tag":"v0.5.4","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"f0698cef846cfd4c95a058fe1971eee59ec384a785178844992dcb11a8a02149","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.4/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.3","channel":"stable","tag":"v0.5.3","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"449ba9f3451b61b8fad40c31c93f3bdbac660f3bf0e4001cbd71497be49a296f","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.3/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.5.3","channel":"stable","tag":"v0.5.3","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"310c491be8295be2d1dcd9488ce50db0cbb9cc0ef8dd294ad0b59581edfbe778","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.3/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.5.3","channel":"stable","tag":"v0.5.3","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"cd0abebe71f521f0665974d6b90badc0cc556c550942bc338b4c06ce620280d4","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.3/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.3","channel":"stable","tag":"v0.5.3","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"c6841281d6b26de57a5e6775d9cf610e4bbb691e362ee112b87b4505ce6c1a8d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.3/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.3","channel":"stable","tag":"v0.5.3","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"33d2ac6224aff4e917fad0c042f7977ee643732acc3f543114f2cdfc65dd35ca","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.3/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.5.3","channel":"stable","tag":"v0.5.3","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"992733a4d1d6d7bafb0183d1afe2803c10439cdddca78eaa710e33fdb6a7a029","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.3/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.5.3","channel":"stable","tag":"v0.5.3","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"ae3f9e4a42960b50caf15427bf396876646e93b0b7772135e950dcb4192bc971","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.3/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.3","channel":"stable","tag":"v0.5.3","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"f3679ebb1257ac8d4e3fefe9ac171c4ea27561b59bac305a6d30460815460683","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.3/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.2","channel":"stable","tag":"v0.5.2","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"dd912b61bbf66fc15be130a64efd69e7f75a739ac94d26eec557a171badce720","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.2/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.5.2","channel":"stable","tag":"v0.5.2","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"69c9da4c61a2a8aea4246b1ae2cc00d31bf4d606599dacb9de0c918ddf9e4494","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.2/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.5.2","channel":"stable","tag":"v0.5.2","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"3cda34fd009b040743867fadba967fe0a50bb98f5b0cb3b8b707d314594f464b","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.2/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.2","channel":"stable","tag":"v0.5.2","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"c46e64d93de932309ef225f59ee099754afda333e11e6b8761cb1f62be120329","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.2/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.2","channel":"stable","tag":"v0.5.2","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"700c9e96d7ba31e3ba9ced85f50ce54478c983dc636a2353fcd2bf7b942d11c7","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.2/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.5.2","channel":"stable","tag":"v0.5.2","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"4b77098cc4d72c0ccb5cac20985087f51075335f5b766c53fc1585d4f0d4afc3","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.2/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.5.2","channel":"stable","tag":"v0.5.2","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"a903042ce878bf4453f807550f62ec5e94cd1ba2795e8b5c0f6e8ea881d355c9","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.2/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.2","channel":"stable","tag":"v0.5.2","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"d89deb20843efb0acad266f102f50f8b375a36ec675919d96e6b593719b79b55","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.2/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.1","channel":"stable","tag":"v0.5.1","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"ccb0c3026dfa516ce12d353a2b048ab072328b1600b447e1b2544de97c0d8542","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.1/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.5.1","channel":"stable","tag":"v0.5.1","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"ed864a2c90aaa461954eb259fbfdb5dff9bbba42bd3e955c510ac09b10ab36fc","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.1/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.5.1","channel":"stable","tag":"v0.5.1","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"270b7bf22ab7b6be1f4069a809bf785eb0195782a1c594a8243013c386d2749d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.1/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.1","channel":"stable","tag":"v0.5.1","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"caa548b391abf5f024313becff945749c373bb9a2ed3594f83023a5249fda719","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.1/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.1","channel":"stable","tag":"v0.5.1","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"aa9bc3965e43044ebba5203a94b4aca93df733cbb023aef7641507a5f52bf2b3","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.1/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.5.1","channel":"stable","tag":"v0.5.1","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"1de15df94b158e13d038048d15f541af22acda9c027b3260bdaf0131cc1e6dc3","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.1/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.5.1","channel":"stable","tag":"v0.5.1","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"f426bfcf6b6a52622a593eb41e869d11b45bceffafec5f17193c0921b8ca472b","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.1/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.1","channel":"stable","tag":"v0.5.1","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"927364fe4a986ef4fb9de872e383dc242bc8085cfc56c219d73fc89f968e19bc","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.1/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.0","channel":"stable","tag":"v0.5.0","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"dd3870dca0291a5f8b8938a809b61326de39c3c457f83e1f290a6d65e633ab65","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.0/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.5.0","channel":"stable","tag":"v0.5.0","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"812b9e45048ab8e0413c500d3b97bf653f5058a158a9e4c607d1a208967759f7","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.0/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.5.0","channel":"stable","tag":"v0.5.0","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"f0b3101da192365f568acfa7c4bf01fa4ead2625c67181b2af9c996ae23d64b2","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.0/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.0","channel":"stable","tag":"v0.5.0","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"ec6fd104c8d95047ffd7fba81e5e7db552239948f12030ce1ef77247651a7e9c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.0/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.5.0","channel":"stable","tag":"v0.5.0","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"3133a8c82b9c7aab1984f4ea617e06f5bf6a6c662ef3eb4a8613f60e6d35e508","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.0/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.5.0","channel":"stable","tag":"v0.5.0","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"49ca03278afc9bb79ea52104c1a35bf0f4fc9900ea8e9b8b2ccd2c73c4d73884","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.0/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.5.0","channel":"stable","tag":"v0.5.0","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"949b76a0f4765131bc5ea135ceb8ce48fdc52b7fc59a48a10fb61faaef9df3cc","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.0/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.5.0","channel":"stable","tag":"v0.5.0","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"a233e07c9f24d3393495c948878fe3f7eab723007ded66f4638788554b3a8133","url":"https://github.com/ocx-sh/ocx/releases/download/v0.5.0/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.4.3","channel":"stable","tag":"v0.4.3","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.gz","sha256":"472ee017adcd82f09562aec042f72e8c4bd58b99543db751a28cfa9b3d5ebcfe","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.3/ocx-aarch64-apple-darwin.tar.gz"},
    {"version":"0.4.3","channel":"stable","tag":"v0.4.3","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"743445a6af87c31644b3534f0fa38a04c5c222493eb4200979cb2745e17a3534","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.3/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.4.3","channel":"stable","tag":"v0.4.3","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.gz","sha256":"3daa14d3b594895a2416dc7757ac91d83983862b64268c99cafcc09cc1b3d9e0","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.3/ocx-aarch64-unknown-linux-gnu.tar.gz"},
    {"version":"0.4.3","channel":"stable","tag":"v0.4.3","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.gz","sha256":"8086b1df8916c9dbea100e7f9468b64c7523c8dbe83a134317fb8f2489c1caf6","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.3/ocx-aarch64-unknown-linux-musl.tar.gz"},
    {"version":"0.4.3","channel":"stable","tag":"v0.4.3","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.gz","sha256":"c4173d36225e1e0ab10d82e196f97f0381e304f79bec2b3d90bc90d4c16f25c6","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.3/ocx-x86_64-apple-darwin.tar.gz"},
    {"version":"0.4.3","channel":"stable","tag":"v0.4.3","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"c566e5c0ef2539aae6f032dfccbd819abf55156be1618c7748da29554e5410ce","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.3/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.4.3","channel":"stable","tag":"v0.4.3","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.gz","sha256":"48c0df49d9eb2ebc4d711a2a3a2278bce1f857c7e208c3763db7e54ad0b19310","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.3/ocx-x86_64-unknown-linux-gnu.tar.gz"},
    {"version":"0.4.3","channel":"stable","tag":"v0.4.3","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.gz","sha256":"cfdf9c7a90af9d8706ce1cf3a80bc1147caf6371cff26a39b8216654b57b61ac","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.3/ocx-x86_64-unknown-linux-musl.tar.gz"},
    {"version":"0.4.2","channel":"stable","tag":"v0.4.2","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"88128f8dd68d21e6de171d89ba21a19b4819787a5233431cb786c778f7a6d897","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.2/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.4.2","channel":"stable","tag":"v0.4.2","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"8b281d6e6d05c7a7fbf61ef6a947fd9b42dc066143e2bd6fa58070f77d25170c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.2/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.4.2","channel":"stable","tag":"v0.4.2","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"0bdfc279c9f13bb5408d5a46cbe8364850b747b4b9d8d8493dd66e7d422f3944","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.2/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.4.2","channel":"stable","tag":"v0.4.2","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"1e4f554d4cc62fadb2da316fb84c6b389fe219f3926029501c1bcde5857f089d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.2/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.4.2","channel":"stable","tag":"v0.4.2","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"09141e70293ab2ffef779ba71fad29e66598c3c714f95e0685be969084b09fc2","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.2/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.4.2","channel":"stable","tag":"v0.4.2","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"138d21e9d95c0e796e31f45b52c70fd18c687de8e964bac32a98d2aa57f51975","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.2/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.4.2","channel":"stable","tag":"v0.4.2","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"80994d095654c5a4b0f904e8706f694fefaf8fdb4b1db2cc335013cae0b18382","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.2/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.4.2","channel":"stable","tag":"v0.4.2","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"393ca679fdc6dc2a7fb82a42eb4d9bceff8355026ec11cbe54d792af15214971","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.2/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.4.1","channel":"stable","tag":"v0.4.1","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"5bb90bb2e32f5994200d902e7723b127b9e1eb306e156e0bfa90451a44bae753","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.1/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.4.1","channel":"stable","tag":"v0.4.1","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"f6130fbddab8605fb1be6a0cda26f25b7800db5b2ffdb9e7e98de5f1a1ce39db","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.1/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.4.1","channel":"stable","tag":"v0.4.1","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"4d2cbb3630fbd9fc91a2ed183d63efa0ab06d00dd26c6b435bc77c4632c2026a","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.1/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.4.1","channel":"stable","tag":"v0.4.1","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"2fdb907dcd15dc09a530f0bff714fb184c3166eade42fc29cb3c74f0e0bf6f77","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.1/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.4.1","channel":"stable","tag":"v0.4.1","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"a78493c77a11051bd59d07ed779a417e16a4176935c5f302b5b6a39564784f91","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.1/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.4.1","channel":"stable","tag":"v0.4.1","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"19a6f7c54a908bee76cb9aa02d7063b5d499e9ada2e2bf78d6f7e0d5f527f790","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.1/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.4.1","channel":"stable","tag":"v0.4.1","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"62a8ba1bdc65dfec8f657b3a249b36b47cd6f1bb7796c64121a5eb1c248636bb","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.1/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.4.1","channel":"stable","tag":"v0.4.1","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"5c6d58cbd897a1409a593fc99e5646bc6eb041cf86d099a49759ce46a89924e3","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.1/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.4.0","channel":"stable","tag":"v0.4.0","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"04f7b2b6a7e71823a7c7f129ab207814dd11a4f867997478f667b622006e99ba","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.0/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.4.0","channel":"stable","tag":"v0.4.0","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"5d03bd79acb25c9f538d4fff07f90ae2fc9d218cc204a77d67e626aed79e9b3f","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.0/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.4.0","channel":"stable","tag":"v0.4.0","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"de722ae2194c4b1f14f804be8188e7b291a524628c6bf1b9c5ba6cacf4930047","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.0/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.4.0","channel":"stable","tag":"v0.4.0","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"d3f7a6a05d2e0359a01e39d09ca42f9ffb663b3f39bf448ded8de762f82966b4","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.0/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.4.0","channel":"stable","tag":"v0.4.0","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"b84039d5a31bf2f3d9f5362911ceda59c8ba45cd08b82f319aa783a53262c74c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.0/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.4.0","channel":"stable","tag":"v0.4.0","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"7cb5cffbcff28837a4b4465e8e81b56b9bb0a7fbd05db57c471f0fa4ce1b3ac9","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.0/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.4.0","channel":"stable","tag":"v0.4.0","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"4ee6fc92243b8ce2a4910a10e730cb3b167e095fd408e5b31751edf7e2b623ea","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.0/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.4.0","channel":"stable","tag":"v0.4.0","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"de8619869aee4e4709246483f011c70d9a107add27e342c53347f3f769e2f4f9","url":"https://github.com/ocx-sh/ocx/releases/download/v0.4.0/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.12","channel":"stable","tag":"v0.3.12","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"17b0370da1a1b64a60ea457180cf1317a24c531d3880449dfc3151bf2859a32d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.12/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.12","channel":"stable","tag":"v0.3.12","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"cbf7c4a73286a734b57b63e28a14777495ca4ddf0882bac2f8f261dffbb7a82f","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.12/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.12","channel":"stable","tag":"v0.3.12","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"b7d530f8ce6976596888a7127fef06506a3cae6657edcd62272429c7cc198933","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.12/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.12","channel":"stable","tag":"v0.3.12","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"7bf3f9a6dcdac2b6135995ea5c4e3af3615dc8615924c7993b717f3a2d31de8a","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.12/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.12","channel":"stable","tag":"v0.3.12","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"4489e87fe0bef540511b50c744986c443150ef7dda87a196d81940e0e03645c4","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.12/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.12","channel":"stable","tag":"v0.3.12","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"a1c3d807073163ee3b5024aab58990a46b72897a721a11901798d9980418ab16","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.12/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.12","channel":"stable","tag":"v0.3.12","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"392752684726968d28222e810af09b418e6181a42e7615611a89fa7a531f6aef","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.12/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.12","channel":"stable","tag":"v0.3.12","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"4603f2afd871b3d7b7661362e6462a671019ea8b5daa3eb9d66a21a0a63ba911","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.12/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.11","channel":"stable","tag":"v0.3.11","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"1fddca752b79fabaebe196d72caf593d727af08c41a8dc0f3fcfe93346346513","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.11/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.11","channel":"stable","tag":"v0.3.11","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"d1f5ae414d0d88f069f4a0941c51ddc76df72421f87d92fea61a74485c669bdb","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.11/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.11","channel":"stable","tag":"v0.3.11","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"2b48c596597fba88e2ec878339cd9caa1dda9893d7af96fd9ab8bcf4306162e3","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.11/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.11","channel":"stable","tag":"v0.3.11","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"8f91d9109b823365b395acba69a7a57905ebd23c0e9259ae16e7bb56c8397dfb","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.11/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.11","channel":"stable","tag":"v0.3.11","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"77fda50fb6e7dc3492f766a90b8cb40670f9943d7b51ce87e99a4e26ba422480","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.11/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.11","channel":"stable","tag":"v0.3.11","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"3c59f0f34d43f0c51f420bb59b5be2d4e836183b549635e44b812057a433f1c5","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.11/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.11","channel":"stable","tag":"v0.3.11","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"44fc65490cf3a9dbdb9a364b4f67e30c6d31363a5927de351a465856b6ebd0b7","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.11/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.11","channel":"stable","tag":"v0.3.11","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"29cff0027a070f3bf85ef9e7616ada5e54e9fc3471988513eb9087c80f79d278","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.11/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.10","channel":"stable","tag":"v0.3.10","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"ed0c29a6cfc92db7eb1d8dca9aa7377ccbd7f1b098ab8c5733a65f580e8346e0","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.10/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.10","channel":"stable","tag":"v0.3.10","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"c5c0abd5a5bc50059238caa352445412c7df03d83afe2319b1686cb3ddaf8981","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.10/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.10","channel":"stable","tag":"v0.3.10","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"030d615ae918725f600e151846de319548a0c85bfa1dfd767e4b815843c947b5","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.10/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.10","channel":"stable","tag":"v0.3.10","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"82333027ba2a4369aca2f301e600f7bd5fd92eb9d77d498c6b6df6868228b65f","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.10/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.10","channel":"stable","tag":"v0.3.10","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"4923c61cebf37ffb3d776c84644c5fc1d452393f71b2ee96cb330f31dcdffdb0","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.10/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.10","channel":"stable","tag":"v0.3.10","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"78fb2191c13cca244108c83f19b589fbe089efe67d8b266396718b95ef036429","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.10/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.10","channel":"stable","tag":"v0.3.10","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"11256eed773fa6bad998662b86279da3093c583ece11b7de8b11a7c43d8ecc69","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.10/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.10","channel":"stable","tag":"v0.3.10","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"8303516985f0f98fce04379a29ee5876a08f8a700adc7c82ccc5c9ac5fa0e002","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.10/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.9","channel":"stable","tag":"v0.3.9","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"fd926d5f24fea3772faf399f2a15f6038288755533db15a63cc264c04ec404a0","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.9/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.9","channel":"stable","tag":"v0.3.9","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"38da7da497f77aaf4402475b717b0663361d25516cf56794a06e76899a185b98","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.9/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.9","channel":"stable","tag":"v0.3.9","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"858395f10a5a4771d2957460834c8a19a8e2d2350ba8803a6d86de35026f9825","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.9/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.9","channel":"stable","tag":"v0.3.9","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"f8dbaf16f55f333a7ac9844b71321573a1b3d9060183c7d3c9a7e36fcc31852e","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.9/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.9","channel":"stable","tag":"v0.3.9","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"57bcce8e22037144874db3101677de87cb3362dc8232292c41904a621a475a27","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.9/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.9","channel":"stable","tag":"v0.3.9","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"e76600633e1d36512bc39eb5ac99e69c14a3fdf52320efc4c73b8e514850b2e4","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.9/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.9","channel":"stable","tag":"v0.3.9","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"525ab935d3d4accaeca9e7b415fa0ea42923e01a20aeea8a6f440a1cba56ab4c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.9/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.9","channel":"stable","tag":"v0.3.9","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"03dad2be00ba9ba873449c756cb44a62497fc1902a9ce5c1c5bb9209adb97f90","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.9/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.8","channel":"stable","tag":"v0.3.8","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"82ebf459841486f95858198104ee3e165be853a589e8681343c9b14ec8fdd6bb","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.8/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.8","channel":"stable","tag":"v0.3.8","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"8091a05024aeea6a99beee9a8253cf007888477ff12094ded2ee3900eaac3ff2","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.8/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.8","channel":"stable","tag":"v0.3.8","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"68ba62c18dcfec05388ed6ec696b7d496c8138dd57a1daf6caa0c4e1478251fc","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.8/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.8","channel":"stable","tag":"v0.3.8","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"f55783ae3b7f11d501d4702124688938a828d8f21a6bb83732b8d712f3d63a1f","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.8/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.8","channel":"stable","tag":"v0.3.8","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"2a07063f2c03bcd5d5dbceee7e7cfb86f830c2dc3f7531e2bf7aff4b2f76b462","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.8/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.8","channel":"stable","tag":"v0.3.8","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"3633810940440c2e32f991ffff2d61f1fe483b7613f859fe7c52229958d93935","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.8/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.8","channel":"stable","tag":"v0.3.8","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"e37476d4064ee32aa53959809278427a3560a71e8048868f061996b9f41307ff","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.8/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.8","channel":"stable","tag":"v0.3.8","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"9bce5a930098af09295c090c31f0ec57220821437fccd0ae3242b4fba5b8ae0d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.8/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.7","channel":"stable","tag":"v0.3.7","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"6699bc6fe23ec2d5136345bab9da2cd067a5ca8727e98584ebf572affffe9ff1","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.7/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.7","channel":"stable","tag":"v0.3.7","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"a8ae6f99fa478cce0320204eafb4cf9ab9835e6a0116acf76e35afde245c2500","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.7/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.7","channel":"stable","tag":"v0.3.7","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"df0216aa2999f4dbfb82ac44e8387a51d66621c58b4d7725355bf454ae4f5c40","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.7/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.7","channel":"stable","tag":"v0.3.7","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"f5204e4afd94588d83807041a17517a8bc818851a86cefe4a3cea0b1e04599ca","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.7/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.7","channel":"stable","tag":"v0.3.7","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"cd85632ce9858e8b442c11f5c0ddff811625c363058672d8ce525bc2d29369d3","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.7/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.7","channel":"stable","tag":"v0.3.7","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"9caa8d5bae17ddde0c88d359513455983a3fa039b2132cbba53ed62e19b137c9","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.7/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.7","channel":"stable","tag":"v0.3.7","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"7ea3ae072deaa0afb1d0b64ee1c14833cf59cd7d515809d2ebd4a8ff6344520e","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.7/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.7","channel":"stable","tag":"v0.3.7","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"46773c6c42affd5491374d459c656c8f5b6d6ec98ac024026aa280ba897adeea","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.7/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.6","channel":"stable","tag":"v0.3.6","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"e641595430f103110f567a653cf31487468570c8f64156f9f20c35476f3e4f41","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.6/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.6","channel":"stable","tag":"v0.3.6","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"940b03b3cf258fde47250516cbe081f0bae3a029da23b0196fc230277392245c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.6/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.6","channel":"stable","tag":"v0.3.6","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"37a5474c1a89011e22cf94a18ce328087fc65a00c3e8cc41b153111887e9ab29","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.6/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.6","channel":"stable","tag":"v0.3.6","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"d89beee2c508e8d1a0c79feba146f2449a581ce24d648dd41c54f03b2a01b5eb","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.6/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.6","channel":"stable","tag":"v0.3.6","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"46a489513e7fcc3cfca9595694d435b665f61ffa0090e425f0a65b37014efbe2","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.6/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.6","channel":"stable","tag":"v0.3.6","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"dbfaea8d84be01494ae2ef8c7e73821fa74c5f4cfe8faa751e8864a92bfe13dd","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.6/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.6","channel":"stable","tag":"v0.3.6","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"d4ab46e226e029f57796953cfe9cfbc081bbcd22ecb6abf69f14b96833f6cde5","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.6/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.6","channel":"stable","tag":"v0.3.6","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"84be1df7dce2a014ca535f64e711b65ef2f27103b350f76958f688679e69f480","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.6/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.5","channel":"stable","tag":"v0.3.5","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"1b8f282659ae6d7c24e2d505ff2d16e4be858ab3f9614753f2b4a78de825bf42","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.5/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.5","channel":"stable","tag":"v0.3.5","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"621cde3b5000d73487f03252dbf6a1e43525d27ec1b0c9c5749f76d1846e411f","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.5/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.5","channel":"stable","tag":"v0.3.5","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"11c9bbe833cac538f862ce9eee0c9d0b2c4e7a765ef7fadce18fe767d6aa83ea","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.5/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.5","channel":"stable","tag":"v0.3.5","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"c31be7b8836a7f811aedc37a2370a7dcb638ef9814a584ed084bdf4d59dd132c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.5/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.5","channel":"stable","tag":"v0.3.5","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"c5b885f3f7f0d761cb62ce3e15d35d2a85a892ac5619664a65dda8ef07017024","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.5/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.5","channel":"stable","tag":"v0.3.5","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"f8a29d280f419718cf6827b255ea61c830a31821793679ebd09a0ee02633533f","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.5/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.5","channel":"stable","tag":"v0.3.5","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"54d637171c9cc43dfb6bb36ff7853dbb68473563a5c8c7958d39e8133bfe8eef","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.5/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.5","channel":"stable","tag":"v0.3.5","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"a0321fcba8e2155c81c91da99d0061005037c204e8ec15fe798979d545205384","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.5/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.4","channel":"stable","tag":"v0.3.4","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"d7e578d2033a3c1826cc3ffb3a65cd943b262544e6053e75a9e4d065307acf51","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.4/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.4","channel":"stable","tag":"v0.3.4","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"24133e64f1fec32b3e5fefe13558f42b6894dcac3edbfcf00a1512fbc64c733c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.4/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.4","channel":"stable","tag":"v0.3.4","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"bf59f2a20730322fcfa8a4f4e986ae6de5fccc2873e77dc532b287cbfecef150","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.4/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.4","channel":"stable","tag":"v0.3.4","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"f8b6b59fe5dda7a396aa95fd21b71fdffe12bcf38c013986984dccf50bf32b72","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.4/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.4","channel":"stable","tag":"v0.3.4","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"bfd3e85269edca0139144d13780d2bc33b6c583a1c559b536a1439d5061fd00d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.4/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.4","channel":"stable","tag":"v0.3.4","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"1912611f8951cd43bdccba7617210ffa8f36901b23ad78aa135c655ef4458552","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.4/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.4","channel":"stable","tag":"v0.3.4","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"154cc74e91324e2d6d438e84c18ec95dddc6f6b750dd4e154f55913c54664c1b","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.4/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.4","channel":"stable","tag":"v0.3.4","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"c5da953379eff8ad88606f81afa49360516c9d42dd4df0ecf7e7fe73c77d03ba","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.4/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.3","channel":"stable","tag":"v0.3.3","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"5d7ee9a13f605b0052d150d023a48bb49c30333945a9889bc19a0e3760e3c758","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.3/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.3","channel":"stable","tag":"v0.3.3","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"2187720b732838845e71aa83b2344bdd5fd372b7a1ec04d94cb86e0a2b405917","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.3/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.3","channel":"stable","tag":"v0.3.3","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"21159c32cc7c18a989d877954692f765ba4a1cfe834615ed073168ba04a4a8f5","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.3/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.3","channel":"stable","tag":"v0.3.3","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"262a0bd676676b88d62cb5add8ed4ae355e578185ee797b7165c8447981d3032","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.3/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.3","channel":"stable","tag":"v0.3.3","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"7655310f068ccec448bb30acfb601506c279f6658e460b95a2cf1a39eefca747","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.3/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.3","channel":"stable","tag":"v0.3.3","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"3852d1311c449e5e34859332df973ba678dc4ceb0a896efac8b50c6d8e5d716d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.3/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.3","channel":"stable","tag":"v0.3.3","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"430d113d8552c1045573705cbde2d8d895b3c68e200aad0056e1cac0540c1a68","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.3/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.3","channel":"stable","tag":"v0.3.3","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"d4e360d6a333ab7fb336d283c7fdb93a1a801795528d796a12221d84af6573c3","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.3/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.2","channel":"stable","tag":"v0.3.2","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"29b35814263c267ce5c28a70c880f6d94dc79f1c7fe67f0fdd40bebe050efcf2","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.2/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.2","channel":"stable","tag":"v0.3.2","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"82019ea49e917a44e0c45e54c40d672389a6a5b4177f675e9e7f02edb7378791","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.2/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.2","channel":"stable","tag":"v0.3.2","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"d7485ab2bb52d217570f88d7479acbecaede216b62b659409c731d856961a897","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.2/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.2","channel":"stable","tag":"v0.3.2","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"46b42e3883ecf3e14a0ffcdd7061b0aef582fb886ac1983c7a3ec1826d06dd9c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.2/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.2","channel":"stable","tag":"v0.3.2","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"d4505e6bd3b067bc8b7b5055670054060e2eeeb69b6fbe88fcadb82e6eebeddb","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.2/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.2","channel":"stable","tag":"v0.3.2","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"a1d3d0a01c363cc0f436e7c521d88a0119389efb0506bdd22cdf34b9d1a5ede0","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.2/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.2","channel":"stable","tag":"v0.3.2","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"115dc5ac3146f99f5d0fc7c07709b203e88d2e45dd697ec6f73b8f30c83c5b90","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.2/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.2","channel":"stable","tag":"v0.3.2","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"0f2b6e92848a36dd1d7c712d0bac8bd352d7b78be275624f81ecd6633013ddbd","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.2/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.1","channel":"stable","tag":"v0.3.1","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"5f2f562898ea2f8be0c3d45a589de55b80fac4d5e3a16c5de426112fd2a88f3f","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.1/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.1","channel":"stable","tag":"v0.3.1","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"4dbbd2f1473ea0597951b6dd3fa36f2bbd2dd596f7c2fdde9652e27ec99da2d6","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.1/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.1","channel":"stable","tag":"v0.3.1","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"e68a9470605385ff8b0e59941cda5acc823b0e6eda36ecda3b5ea83f37c23d42","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.1/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.1","channel":"stable","tag":"v0.3.1","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"e675e1b516cce5b9f1dd87436c735f48f2a8665aedda2a6d97b7125860920f4d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.1/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.1","channel":"stable","tag":"v0.3.1","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"232ec3e97882fb5c7c69ade2597b89d0192ea567be035a1fb599af51c59914e1","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.1/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.1","channel":"stable","tag":"v0.3.1","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"5946990d9b1566048904892378775dd842ced829616281ccdc58c98acd5968ca","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.1/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.1","channel":"stable","tag":"v0.3.1","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"0d0d0c26cb7c658b4abcc4e09d94ca7a7ba859c01e49ffbedc3ca897499d7aa4","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.1/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.1","channel":"stable","tag":"v0.3.1","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"e2c88edcfe6257967c759902c62e9cd9ebb1a9e4d01071c1b60a97be53d4dc58","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.1/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.0","channel":"stable","tag":"v0.3.0","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"b64e44c32fbc83bf6927699f7b95ae4ce5e1f1e79916fc449bd505a7a21b85e7","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.0/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.3.0","channel":"stable","tag":"v0.3.0","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"1580413b9c5cde815f19ad8fdfb805fea9bd6d764d56b22761c14498cde25535","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.0/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.3.0","channel":"stable","tag":"v0.3.0","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"6edecaa060891cc517c295c9398149806b5e090070a8c6aca88e3b3250599ab5","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.0/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.0","channel":"stable","tag":"v0.3.0","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"338adc46a904a1bfed50cb056adb20bfd457e71db80ecc3cc55af9a5287c76b8","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.0/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.3.0","channel":"stable","tag":"v0.3.0","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"a561332347d8025e6023e8d91f4e8f01c761c1dd2044afbf26b61cae4906e592","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.0/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.3.0","channel":"stable","tag":"v0.3.0","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"41ec66f2cb5dc0ad43e26ba564bfa3ec3e5a526d814e39a40ea7af61e863c2e2","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.0/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.3.0","channel":"stable","tag":"v0.3.0","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"c73f40031889256f523589d1dceaad1212fc36c52cc61d941bb24957bba44e30","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.0/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.3.0","channel":"stable","tag":"v0.3.0","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"63eab66442f780f64041a6298e420ebfbc34b2de5da17b83e198689b840d32fd","url":"https://github.com/ocx-sh/ocx/releases/download/v0.3.0/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.2.1","channel":"stable","tag":"v0.2.1","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"031c4d2d06992d9e5c3ed196f4e61c3b47d83df8dd192b6b18f8f36c551c50ce","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.1/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.2.1","channel":"stable","tag":"v0.2.1","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"62e393115f57f8421f25497d6b63eed63c05a8d94f2e83edda6a3f979a2e047d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.1/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.2.1","channel":"stable","tag":"v0.2.1","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"58a377c9fd7a61efb9e61e74f6030d81dc55fae7275dd5c86f306bceafa7ac5a","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.1/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.2.1","channel":"stable","tag":"v0.2.1","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"0d027a670e72a8f5fdd0164eb41834add0d071e55b8d642c18107bec094640eb","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.1/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.2.1","channel":"stable","tag":"v0.2.1","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"c81ab1309ad5cc50de385871b2431d8fe5a9e99d0d858717c0a63a3a7114aa6d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.1/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.2.1","channel":"stable","tag":"v0.2.1","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"63ea0bd39000180bf337f630065d65cac06dbbbfd3a22635039077619053983a","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.1/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.2.1","channel":"stable","tag":"v0.2.1","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"3cf44dd0b03224d8521e929344ad64518352b14b54f686a4e970807f35d88915","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.1/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.2.1","channel":"stable","tag":"v0.2.1","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"6d6dc2892c34c6f3488a280182e6f98968ba75a84c3fd42004eb7537523f4103","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.1/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.2.0","channel":"stable","tag":"v0.2.0","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"97e3db904dbc947ffe9c2e0cc21e23f9ba8fea11fb18b1bc33d07c1d8715a13d","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.0/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.2.0","channel":"stable","tag":"v0.2.0","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"1100b2bfaf198654f9d7d35a57778e617a4ea8aaff1b43aaa29771a2355f4bd9","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.0/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.2.0","channel":"stable","tag":"v0.2.0","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"dec16de83d9f8b6b984ab55feb4a76ec4dd68ad7658a16dc766cf330bb09f804","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.0/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.2.0","channel":"stable","tag":"v0.2.0","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"5e82a82a27371d7de2c3d36dc723fb79d2eaeff005cafc1dba63bb71f49f0b28","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.0/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.2.0","channel":"stable","tag":"v0.2.0","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"e3a71f7da5448aaca8d63d273abbf5ef5a4d52ad4252db903f4d0ae8cf47ec4b","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.0/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.2.0","channel":"stable","tag":"v0.2.0","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"d883b9ba36dfb70f58a5aec2c9b04472ecb493577fb1ad2811cc528461e41f70","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.0/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.2.0","channel":"stable","tag":"v0.2.0","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"a5fc05a43f9e767f7de1289613899c80470ea671c9bba96b276e37f61732b81a","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.0/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.2.0","channel":"stable","tag":"v0.2.0","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"975149a28168b3e42b4a0682005a3c34fbb75ad4c07d2e218a578b786f028887","url":"https://github.com/ocx-sh/ocx/releases/download/v0.2.0/ocx-x86_64-unknown-linux-musl.tar.xz"},
    {"version":"0.1.0","channel":"stable","tag":"v0.1.0","target":"aarch64-apple-darwin","filename":"ocx-aarch64-apple-darwin.tar.xz","sha256":"d308d7605ea6ecce18b1934fc5a52f22c1b50101dd3029967fe47e63d8073ddc","url":"https://github.com/ocx-sh/ocx/releases/download/v0.1.0/ocx-aarch64-apple-darwin.tar.xz"},
    {"version":"0.1.0","channel":"stable","tag":"v0.1.0","target":"aarch64-pc-windows-msvc","filename":"ocx-aarch64-pc-windows-msvc.zip","sha256":"a7d4a82be860b3a485c67d6bff9ecdfaff0f68186411490baa7f15095b977aca","url":"https://github.com/ocx-sh/ocx/releases/download/v0.1.0/ocx-aarch64-pc-windows-msvc.zip"},
    {"version":"0.1.0","channel":"stable","tag":"v0.1.0","target":"aarch64-unknown-linux-gnu","filename":"ocx-aarch64-unknown-linux-gnu.tar.xz","sha256":"b21b0d6f2e36f5f64bbf799b165ae6c94ac603714d18fcc92e916187f5cc7490","url":"https://github.com/ocx-sh/ocx/releases/download/v0.1.0/ocx-aarch64-unknown-linux-gnu.tar.xz"},
    {"version":"0.1.0","channel":"stable","tag":"v0.1.0","target":"aarch64-unknown-linux-musl","filename":"ocx-aarch64-unknown-linux-musl.tar.xz","sha256":"c0da48e8991956ecb5419a811d8220fc23bc9612dd9fd162604cd0314912f541","url":"https://github.com/ocx-sh/ocx/releases/download/v0.1.0/ocx-aarch64-unknown-linux-musl.tar.xz"},
    {"version":"0.1.0","channel":"stable","tag":"v0.1.0","target":"x86_64-apple-darwin","filename":"ocx-x86_64-apple-darwin.tar.xz","sha256":"3bee03099bfa89550dd3c89c04c1d25b5b4e1526eeedad6956e4497431f3dadf","url":"https://github.com/ocx-sh/ocx/releases/download/v0.1.0/ocx-x86_64-apple-darwin.tar.xz"},
    {"version":"0.1.0","channel":"stable","tag":"v0.1.0","target":"x86_64-pc-windows-msvc","filename":"ocx-x86_64-pc-windows-msvc.zip","sha256":"7daa31fb8e6be8688dc9331a204b6fa0e3d35beaa441c4c0f149e1358141654c","url":"https://github.com/ocx-sh/ocx/releases/download/v0.1.0/ocx-x86_64-pc-windows-msvc.zip"},
    {"version":"0.1.0","channel":"stable","tag":"v0.1.0","target":"x86_64-unknown-linux-gnu","filename":"ocx-x86_64-unknown-linux-gnu.tar.xz","sha256":"b2c344c44ec3d24a42f962d16653a61c4276034b6dfb5d805405a0b32b697caf","url":"https://github.com/ocx-sh/ocx/releases/download/v0.1.0/ocx-x86_64-unknown-linux-gnu.tar.xz"},
    {"version":"0.1.0","channel":"stable","tag":"v0.1.0","target":"x86_64-unknown-linux-musl","filename":"ocx-x86_64-unknown-linux-musl.tar.xz","sha256":"01cfdbd80bd7cf3c180e02e816b1b0b3a4914de78a9fd238b8250e0180686489","url":"https://github.com/ocx-sh/ocx/releases/download/v0.1.0/ocx-x86_64-unknown-linux-musl.tar.xz"}
  ]
}
]=])
# --- END OCX DIST SNAPSHOT ---
# gersemi: on

# The plain variables above live in the scope that included this file: a
# function that includes it, or a subdirectory, takes them away again. The
# commands read these GLOBAL copies instead.
set_property(GLOBAL PROPERTY __OCX_PIN_VERSION "${__OCX_PIN_VERSION}")
set_property(GLOBAL PROPERTY __OCX_DIST_JSON "${__OCX_DIST_JSON}")

# The frozen ocx 0.7.0 contract: the lowest ocx this module drives, and the
# numbers the handshake must find in `ocx --format json version`. Each entry
# is <path in the contract object, joined by "/">=<number>. Extra numbers in
# the report are tolerated; a different number refuses the binary.
set(__OCX_CONTRACT_FLOOR "0.7.0")
set(
  __OCX_CONTRACT
  "errors=2"
  "commands/version=1"
  "commands/status=1"
  "commands/env=2"
  "commands/exec=2"
  "commands/package env=2"
  "commands/package exec=2"
  "reports/VersionData=2"
  "reports/StatusReport=2"
  "reports/EnvVars=2"
)
set_property(GLOBAL PROPERTY __OCX_CONTRACT_FLOOR "${__OCX_CONTRACT_FLOOR}")
set_property(GLOBAL PROPERTY __OCX_CONTRACT "${__OCX_CONTRACT}")

# --- Refusals ---------------------------------------------------------------

# Every refusal reads `find_ocx: <what>. Fix: <one action>.`
function(__ocx_refuse what fix)
  message(FATAL_ERROR "find_ocx: ${what}. Fix: ${fix}.")
endfunction()

# A rejected candidate that discovery may step over; the final refusal lists it.
function(__ocx_skip text)
  set_property(GLOBAL APPEND_STRING PROPERTY __OCX_REJECTED "\n  - ${text}")
endfunction()

# --- Knobs and host ---------------------------------------------------------

# <out> = value of the CMake variable <name>, else of the environment variable,
# else unset. A defined variable wins even when empty; empty means unset.
function(__ocx_knob out name)
  unset(${out} PARENT_SCOPE)
  if(DEFINED ${name})
    set(value "${${name}}")
  elseif(DEFINED ENV{${name}})
    set(value "$ENV{${name}}")
  else()
    return()
  endif()
  if(NOT value STREQUAL "")
    set(${out} "${value}" PARENT_SCOPE)
  endif()
endfunction()

function(__ocx_exe_name out)
  if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
    set(${out} "ocx.exe" PARENT_SCOPE)
  else()
    set(${out} "ocx" PARENT_SCOPE)
  endif()
endfunction()

# <out> = the host's release target, empty on an unsupported host. Uses the
# host variables, not CMAKE_SYSTEM_*: a cross build would fetch a tool that cannot run here.
function(__ocx_host_target out)
  cmake_host_system_information(RESULT cpu QUERY OS_PLATFORM)
  if(cpu MATCHES "^(x86_64|AMD64|amd64)$")
    set(arch x86_64)
  elseif(cpu MATCHES "^(aarch64|arm64|ARM64)$")
    set(arch aarch64)
  else()
    set(${out} "" PARENT_SCOPE)
    return()
  endif()
  if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
    set(${out} "${arch}-unknown-linux-musl" PARENT_SCOPE)
  elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Darwin")
    set(${out} "${arch}-apple-darwin" PARENT_SCOPE)
  elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
    set(${out} "${arch}-pc-windows-gnullvm" PARENT_SCOPE)
  else()
    set(${out} "" PARENT_SCOPE)
  endif()
endfunction()

# <out> = <cache root>/find_ocx/v1, empty when the host has no cache directory.
function(__ocx_cache_root out)
  __ocx_knob(root OCX_BOOTSTRAP_CACHE)
  if(NOT DEFINED root)
    if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
      set(root "$ENV{LOCALAPPDATA}")
    elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Darwin" AND NOT "$ENV{HOME}" STREQUAL "")
      set(root "$ENV{HOME}/Library/Caches")
    elseif(NOT "$ENV{XDG_CACHE_HOME}" STREQUAL "" AND IS_ABSOLUTE "$ENV{XDG_CACHE_HOME}")
      set(root "$ENV{XDG_CACHE_HOME}")
    elseif(NOT "$ENV{HOME}" STREQUAL "")
      set(root "$ENV{HOME}/.cache")
    endif()
  endif()
  if(DEFINED root AND NOT root STREQUAL "")
    file(TO_CMAKE_PATH "${root}" root)
    if(NOT IS_ABSOLUTE "${root}" OR root MATCHES ";")
      __ocx_refuse(
        "the ocx cache root '${root}' is not an absolute path without a semicolon"
        "set OCX_BOOTSTRAP_CACHE to an absolute directory"
      )
    endif()
    set(${out} "${root}/find_ocx/v1" PARENT_SCOPE)
  else()
    set(${out} "" PARENT_SCOPE)
  endif()
endfunction()

# --- Handshake --------------------------------------------------------------

# <out> = a reason, or `OK|<core>|<full>`. Never memoised: the module writes
# the staged and installed paths, so a path can hold another binary next time.
function(__ocx_handshake out path)
  get_property(floor GLOBAL PROPERTY __OCX_CONTRACT_FLOOR)
  get_property(table GLOBAL PROPERTY __OCX_CONTRACT)

  # OCX_QUIET=1 empties every success report, so the child runs with it off.
  set(had_quiet FALSE)
  if(DEFINED ENV{OCX_QUIET})
    set(had_quiet TRUE)
    set(saved_quiet "$ENV{OCX_QUIET}")
  endif()
  set(ENV{OCX_QUIET} 0)
  execute_process(
    COMMAND "${path}" --format json version
    RESULT_VARIABLE rc
    OUTPUT_VARIABLE report
    ERROR_QUIET
    ENCODING UTF-8
    TIMEOUT 20
  )
  if(had_quiet)
    set(ENV{OCX_QUIET} "${saved_quiet}")
  else()
    unset(ENV{OCX_QUIET})
  endif()

  # A timeout sets rc to text, not a number.
  if(NOT rc MATCHES "^[0-9]+$")
    if(rc MATCHES "[Tt]imeout")
      set(result "timed out")
    else()
      set(result "did not run")
    endif()
  elseif(NOT rc EQUAL 0)
    set(result "exit ${rc}")
  else()
    string(JSON full ERROR_VARIABLE err GET "${report}" version)
    string(REGEX REPLACE "[-+].*$" "" core "${full}")
    if(
      err
      OR NOT full MATCHES "^[0-9][0-9A-Za-z.+-]*$"
      OR NOT core MATCHES "^[0-9]+\\.[0-9]+\\.[0-9]+$"
    )
      set(result "not ocx JSON")
    elseif(core VERSION_LESS floor)
      set(result "ocx ${full} is below ${floor}")
    else()
      string(JSON contract ERROR_VARIABLE err TYPE "${report}" contract)
      if(err OR NOT contract STREQUAL "OBJECT")
        set(result "ocx ${full} reports no contract")
      else()
        set(result "OK|${core}|${full}")
      endif()
      foreach(entry IN LISTS table)
        if(NOT result MATCHES "^OK")
          break()
        endif()
        string(REGEX MATCH "^(.*)=([0-9]+)$" unused "${entry}")
        set(key "${CMAKE_MATCH_1}")
        set(want "${CMAKE_MATCH_2}")
        string(REPLACE "/" ";" parts "${key}")
        string(JSON got ERROR_VARIABLE err GET "${report}" contract ${parts})
        if(err OR NOT got MATCHES "^[0-9]+$")
          set(got "missing")
        endif()
        if(NOT got STREQUAL want)
          string(REPLACE "/" " " key "${key}")
          set(result "contract ${key} is ${got}, find_ocx needs ${want}")
        endif()
      endforeach()
    endif()
  endif()
  set(${out} "${result}" PARENT_SCOPE)
endfunction()

# <reason_var> = empty when <path> is usable, else why not; <core_var> and
# <full_var> then hold its versions. Includes the OCX_INSTALL_VERSION requirement.
function(__ocx_check reason_var core_var full_var path)
  set(reason "")
  get_filename_component(ext "${path}" LAST_EXT)
  string(TOLOWER "${ext}" ext)
  if(ext STREQUAL ".bat" OR ext STREQUAL ".cmd")
    set(reason "is a ${ext} script, not a binary")
  elseif(NOT IS_ABSOLUTE "${path}")
    set(reason "is not an absolute path")
  elseif(path MATCHES ";")
    set(reason "contains a semicolon")
  elseif(NOT EXISTS "${path}" OR IS_DIRECTORY "${path}")
    set(reason "does not exist")
  else()
    __ocx_handshake(result "${path}")
    if(result MATCHES "^OK\\|([^|]*)\\|(.*)$")
      set(core "${CMAKE_MATCH_1}")
      set(full "${CMAKE_MATCH_2}")
      get_property(req GLOBAL PROPERTY __OCX_REQUIRE)
      if("${req}" STREQUAL "latest" OR "${req}" STREQUAL "latest_next")
        set(reason "OCX_INSTALL_VERSION=${req} can only be met by a download")
      elseif(
        NOT "${req}" STREQUAL ""
        AND NOT "${req}" STREQUAL "${core}"
        AND NOT "${req}" STREQUAL "${full}"
      )
        set(reason "ocx ${full} is not the requested ${req}")
      endif()
    else()
      set(reason "${result}")
    endif()
  endif()
  set(${reason_var} "${reason}" PARENT_SCOPE)
  set(${core_var} "${core}" PARENT_SCOPE)
  set(${full_var} "${full}" PARENT_SCOPE)
endfunction()

# find_program validator: signature fixed by CMake, `fn(<result-var-name> <path>)`.
function(__ocx_validate result path)
  __ocx_check(reason core full "${path}")
  if(NOT reason STREQUAL "")
    __ocx_skip("${path}: ${reason}")
    set(${result} FALSE PARENT_SCOPE)
  endif()
endfunction()

# --- Cache: staging, source record, install ---------------------------------

# <out> = a fresh, empty staging directory for <key> (a version and target, or
# a label). It sits inside the cache root so the install rename stays on one
# filesystem.
function(__ocx_stage out cache_root key)
  set(dir "${cache_root}/.staging/${key}")
  file(REMOVE_RECURSE "${dir}")
  file(MAKE_DIRECTORY "${dir}")
  set(${out} "${dir}" PARENT_SCOPE)
endfunction()

# Records where the staged binary came from. Row 5 re-hashes against it.
# The optional last argument is a JSON fragment of more members, already
# starting with a comma. The caller guarantees it holds no secret.
function(
  __ocx_write_source
  staging
  source
  version
  target
  sha256
)
  file(
    WRITE "${staging}/source.json"
    "{\"source\": \"${source}\", \"version\": \"${version}\", \"target\": \"${target}\", \"binary_sha256\": \"${sha256}\"${ARGN}}\n"
  )
endfunction()

# Moves <staging> (the binary plus source.json) to <cache>/<version>/<target>
# and sets <out> to the installed binary. An identical entry stays as it is
# unless <force> is true; a different one is replaced. Plain file(RENAME): NO_REPLACE of a directory
# onto a missing destination fails on Linux (measured).
function(
  __ocx_install
  out
  staging
  cache_root
  version
  target
)
  set(force ${ARGV5})
  __ocx_exe_name(exe)
  set(dest "${cache_root}/${version}/${target}")
  file(LOCK "${cache_root}/.lock" GUARD FUNCTION TIMEOUT 120 RESULT_VARIABLE locked)
  if(NOT locked EQUAL 0)
    __ocx_refuse(
      "could not lock the ocx cache ${cache_root} (${locked})"
      "remove ${cache_root}/.lock if no other configure runs"
    )
  endif()
  file(SHA256 "${staging}/${exe}" staged_hash)
  if(EXISTS "${dest}/${exe}")
    file(SHA256 "${dest}/${exe}" cached_hash)
  endif()
  if(force OR NOT DEFINED cached_hash OR NOT cached_hash STREQUAL staged_hash)
    file(REMOVE_RECURSE "${dest}")
    file(MAKE_DIRECTORY "${cache_root}/${version}")
    file(RENAME "${staging}" "${dest}" RESULT moved)
    if(NOT moved STREQUAL "0")
      __ocx_refuse(
        "could not install ocx into ${dest} (${moved})"
        "check that ${cache_root} is writable"
      )
    endif()
  else()
    file(REMOVE_RECURSE "${staging}")
  endif()
  set(${out} "${dest}/${exe}" PARENT_SCOPE)
endfunction()

# --- Download ---------------------------------------------------------------

# <out> = scheme, host and path of <url>: no query or fragment, and nothing at all when it holds an '@'. The
# only form of a URL that a message or source.json may carry.
function(__ocx_url_display out url)
  # An '@' anywhere may belong to userinfo whose password holds '/', '?' or '#': print nothing of it.
  if(url MATCHES "@")
    set(${out} "(a URL with an @ sign, not shown)" PARENT_SCOPE)
  elseif(url MATCHES "^([A-Za-z][A-Za-z0-9+.-]*)://([^/?#]*)([^?#]*)")
    set(scheme "${CMAKE_MATCH_1}")
    set(authority "${CMAKE_MATCH_2}")
    set(path "${CMAKE_MATCH_3}")
    set(${out} "${scheme}://${authority}${path}" PARENT_SCOPE)
  else()
    set(${out} "(not an URL)" PARENT_SCOPE)
  endif()
endfunction()

# Refuses a URL that is not https, has no host, carries userinfo or holds a
# character outside the plain URL set. Never echoes the URL, only its display form.
function(__ocx_url_check url what)
  __ocx_url_display(shown "${url}")
  if(NOT url MATCHES "^https://")
    __ocx_refuse(
      "${what} ${shown} is not an https URL"
      "use an https:// URL; plain http is never used"
    )
  endif()
  if(url MATCHES "[^A-Za-z0-9._~:/?#@!$&'()*+,=%-]")
    __ocx_refuse(
      "${what} ${shown} holds a character that a URL should not carry"
      "percent-encode it"
    )
  endif()
  if(url MATCHES "@")
    __ocx_refuse(
      "${what} ${shown} carries credentials in the URL"
      "remove the user and password; a mirror must allow anonymous read (see .claude/rules/mirror-auth.md)"
    )
  endif()
  string(REGEX MATCH "^https://([^/?#]*)" unused "${url}")
  set(authority "${CMAKE_MATCH_1}")
  if(authority STREQUAL "")
    __ocx_refuse("${what} has no host" "give a URL such as https://host/path")
  endif()
endfunction()

# Downloads <url> to <dest> over verified TLS, up to three attempts. Retries
# curl 7 (refused), 28 (timeout) and HTTP 408, 429, 5xx after 1 s, then 2 s.
# STATUS holds curl's code only; the HTTP code is read from LOG, whose text
# also holds query tokens and Authorization headers: LOG is never printed or
# stored, and is unset before this function returns. A hop to plain http
# (LOG: "Issue another request to this URL: 'http:") refuses the transfer.
# A failed attempt leaves no file.
#
# The hash is checked here with file(SHA256), not with EXPECTED_HASH (measured
# on CMake 3.25, 3.31 and 4.4): EXPECTED_HASH raises a non-fatal CMake error
# that marks the whole configure failed, also after an HTTP error that a
# retry then cures. Checking it ourselves keeps a retried transfer clean and
# gives a refusal that names the cause.
function(__ocx_fetch url dest what)
  cmake_parse_arguments(PARSE_ARGV 3 arg "" "SHA256" "")
  if(NOT "${arg_UNPARSED_ARGUMENTS}" STREQUAL "")
    __ocx_refuse(
      "__ocx_fetch: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}"
      "report this as a find_ocx bug"
    )
  endif()
  __ocx_url_display(shown "${url}")
  # __OCX_DOWNLOAD_TIMEOUT is a test seam, not a documented knob. Digits only:
  # a ';' would add file(DOWNLOAD) options, a later TLS_VERIFY OFF among them.
  __ocx_knob(seconds __OCX_DOWNLOAD_TIMEOUT)
  if(NOT DEFINED seconds)
    set(seconds 120)
  elseif(NOT seconds MATCHES "^[0-9]+$")
    __ocx_refuse("__OCX_DOWNLOAD_TIMEOUT '${seconds}' is not a number of seconds" "unset it")
  endif()
  set(
    options
    TLS_VERIFY
    ON
    TIMEOUT
    "${seconds}"
    INACTIVITY_TIMEOUT
    "${seconds}"
  )
  __ocx_knob(ca OCX_INSTALL_CA_BUNDLE)
  if(DEFINED ca)
    list(APPEND options TLS_CAINFO "${ca}")
  endif()

  set(delay 1)
  set(tries 0)
  foreach(attempt RANGE 1 3)
    set(tries ${attempt})
    file(DOWNLOAD "${url}" "${dest}" ${options} STATUS status LOG log)
    list(GET status 0 code)
    list(GET status 1 reason)
    # A hop to plain http is refused whatever its outcome: the request has gone out.
    if(log MATCHES "Issue another request to this URL: 'http:")
      unset(log)
      file(REMOVE "${dest}")
      __ocx_refuse(
        "the download of ${what} ${shown} was redirected to plain http"
        "fix the server or mirror so that it redirects to https only"
      )
    endif()
    if(code EQUAL 0)
      unset(log)
      if(DEFINED arg_SHA256)
        file(SHA256 "${dest}" actual)
        if(NOT actual STREQUAL arg_SHA256)
          file(REMOVE "${dest}")
          __ocx_refuse(
            "${what} ${shown} has sha256 ${actual}, not the ${arg_SHA256} that was expected"
            "use the original file; a mirror must serve the exact bytes of the release, and a changed byte is refused"
          )
        endif()
      endif()
      return()
    endif()
    file(REMOVE "${dest}")
    set(http "")
    if(log MATCHES "The requested URL returned error: ([0-9]+)")
      set(http "${CMAKE_MATCH_1}")
    endif()
    unset(log)
    if(code EQUAL 7 OR code EQUAL 28 OR http MATCHES "^(408|429|5[0-9][0-9])$")
      if(attempt LESS 3)
        # Probe: a failed sleep only shortens the wait between attempts.
        execute_process(COMMAND "${CMAKE_COMMAND}" -E sleep ${delay} RESULT_VARIABLE slept)
        math(EXPR delay "${delay} * 2")
        continue()
      endif()
    endif()
    break()
  endforeach()

  if(NOT http STREQUAL "")
    set(why "HTTP ${http}")
  else()
    set(why "curl error ${code}, ${reason}")
  endif()
  if(code EQUAL 60)
    set(fix "set OCX_INSTALL_CA_BUNDLE to the CA bundle that signed the server certificate")
  else()
    set(fix "check the URL and the network, or set OCX_EXECUTABLE to an ocx you already have")
  endif()
  __ocx_refuse("could not download ${what} ${shown} (${why}, ${tries} attempt(s))" "${fix}")
endfunction()

# <row> = the JSON object of the first release in <manifest> for <version> and
# <target>, empty when none. Rows of other versions are never looked at.
function(__ocx_find_row row manifest version target)
  set(${row} "" PARENT_SCOPE)
  string(JSON count ERROR_VARIABLE err LENGTH "${manifest}" releases)
  if(err OR count EQUAL 0)
    return()
  endif()
  math(EXPR last "${count} - 1")
  foreach(i RANGE ${last})
    string(JSON v ERROR_VARIABLE err GET "${manifest}" releases ${i} version)
    if(err OR NOT v STREQUAL version)
      continue()
    endif()
    string(JSON t ERROR_VARIABLE err GET "${manifest}" releases ${i} target)
    if(err OR NOT t STREQUAL target)
      continue()
    endif()
    string(JSON found GET "${manifest}" releases ${i})
    set(${row} "${found}" PARENT_SCOPE)
    return()
  endforeach()
endfunction()

# <out> = string member <key> of the JSON object <row>, empty when absent.
function(__ocx_field out row key)
  string(JSON value ERROR_VARIABLE err GET "${row}" ${key})
  if(err)
    set(value "")
  endif()
  set(${out} "${value}" PARENT_SCOPE)
endfunction()

# Contract for the download step. Inputs:
#   TARGET      release target triple (host's, or the TRIPLE argument)
#   CACHE_ROOT  <cache>/find_ocx/v1, never empty here
#   VERSION     requirement: empty, X.Y.Z, latest or latest_next (already validated)
#   FORCE       replace a cache entry instead of reusing it
# Result: <out> = absolute path of the installed binary. The caller publishes it.
function(__ocx_ensure out)
  cmake_parse_arguments(PARSE_ARGV 1 arg "FORCE" "TARGET;CACHE_ROOT;VERSION" "")
  if(NOT "${arg_UNPARSED_ARGUMENTS}" STREQUAL "")
    __ocx_refuse(
      "__ocx_ensure: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}"
      "report this as a find_ocx bug"
    )
  endif()
  set(target "${arg_TARGET}")
  set(cache_root "${arg_CACHE_ROOT}")
  __ocx_exe_name(exe)
  get_property(floor GLOBAL PROPERTY __OCX_CONTRACT_FLOOR)

  # Knobs and every URL, before the first request.
  __ocx_knob(dist_url OCX_INSTALL_DIST_URL)
  __ocx_knob(mirror OCX_INSTALL_MIRROR_URL)
  if(DEFINED dist_url)
    __ocx_url_check("${dist_url}" "OCX_INSTALL_DIST_URL")
  endif()
  if(DEFINED mirror)
    __ocx_url_check("${mirror}" "OCX_INSTALL_MIRROR_URL")
  endif()

  # 1. The manifest.
  if(DEFINED dist_url)
    __ocx_url_display(manifest_shown "${dist_url}")
    string(REGEX REPLACE "^.*/" "" last_segment "${manifest_shown}")
    set(manifest_hash "")
    string(LENGTH "${last_segment}" segment_length)
    if(last_segment MATCHES "^([0-9a-f]+)\\.json$" AND segment_length EQUAL 69)
      set(manifest_hash "${CMAKE_MATCH_1}")
    else()
      message(
        WARNING
        "find_ocx: the manifest ${manifest_shown} is checked by TLS alone. "
        "Name it <sha256>.json to pin its content."
      )
    endif()
    string(RANDOM LENGTH 8 ALPHABET "0123456789abcdef" token)
    __ocx_stage(mstage "${cache_root}" "manifest-${token}")
    set(fetch_args "${dist_url}" "${mstage}/dist.json" "the manifest")
    if(NOT manifest_hash STREQUAL "")
      list(APPEND fetch_args SHA256 "${manifest_hash}")
    endif()
    __ocx_fetch(${fetch_args})
    file(SIZE "${mstage}/dist.json" manifest_size)
    if(manifest_size GREATER 1048576)
      file(REMOVE_RECURSE "${mstage}")
      __ocx_refuse(
        "the manifest ${manifest_shown} is larger than 1 MiB"
        "serve a manifest that lists releases only"
      )
    endif()
    file(READ "${mstage}/dist.json" manifest)
    file(REMOVE_RECURSE "${mstage}")
    set(manifest_label "${manifest_shown}")
    set(custom TRUE)
  else()
    get_property(manifest GLOBAL PROPERTY __OCX_DIST_JSON)
    set(manifest_label "embedded")
    set(custom FALSE)
  endif()
  string(JSON schema ERROR_VARIABLE err GET "${manifest}" schema)
  if(err OR NOT schema STREQUAL "1")
    __ocx_refuse(
      "the manifest (${manifest_label}) is not valid JSON of schema 1"
      "use a dist.json as setup.ocx.sh serves it"
    )
  endif()

  # 2. The version.
  set(version "${arg_VERSION}")
  if(version STREQUAL "")
    if(custom)
      set(version latest)
    else()
      get_property(version GLOBAL PROPERTY __OCX_PIN_VERSION)
    endif()
  endif()
  if(version STREQUAL "latest" OR version STREQUAL "latest_next")
    set(pointer "${version}")
    string(JSON kind ERROR_VARIABLE err TYPE "${manifest}" ${pointer})
    if(err OR NOT kind STREQUAL "OBJECT")
      __ocx_refuse(
        "the manifest (${manifest_label}) has no ${pointer} release"
        "ask for an exact X.Y.Z, or use a manifest that sets ${pointer}"
      )
    endif()
    string(JSON version ERROR_VARIABLE err GET "${manifest}" ${pointer} version)
    if(err)
      __ocx_refuse(
        "the ${pointer} entry of the manifest (${manifest_label}) has no version"
        "use a manifest that names the version"
      )
    endif()
  endif()
  if(NOT version MATCHES "^[0-9][0-9A-Za-z.+-]*$")
    __ocx_refuse(
      "the version to download is not a version"
      "use a manifest or OCX_INSTALL_VERSION that gives X.Y.Z"
    )
  endif()
  string(REGEX REPLACE "[-+].*$" "" core "${version}")
  if(NOT core MATCHES "^[0-9]+\\.[0-9]+\\.[0-9]+$")
    __ocx_refuse("the version ${version} has no X.Y.Z core" "ask for a version such as ${floor}")
  endif()
  if(core VERSION_LESS floor)
    __ocx_refuse(
      "ocx ${version} is below ${floor}, the oldest ocx this module drives, so it is not downloaded"
      "use a route that works today: set OCX_EXECUTABLE, or put ocx ${floor} or newer on PATH, or set OCX_INSTALL_BINARY with OCX_INSTALL_BINARY_SHA256, or point OCX_INSTALL_DIST_URL at a manifest that lists ${floor} or newer"
    )
  endif()

  # 3. The row for this version and target, validated alone.
  __ocx_find_row(row "${manifest}" "${version}" "${target}")
  if(row STREQUAL "")
    __ocx_refuse(
      "the manifest (${manifest_label}) lists no ocx ${version} for ${target}"
      "ask for a version it lists, or pass TRIPLE for another target"
    )
  endif()
  __ocx_field(row_sha "${row}" sha256)
  __ocx_field(tag "${row}" tag)
  __ocx_field(filename "${row}" filename)
  __ocx_field(row_url "${row}" url)
  string(LENGTH "${row_sha}" sha_length)
  if(NOT row_sha MATCHES "^[0-9a-f]+$" OR NOT sha_length EQUAL 64)
    __ocx_refuse(
      "the manifest row for ocx ${version} has no 64-digit lowercase sha256"
      "fix the manifest"
    )
  endif()
  foreach(field tag filename)
    if(NOT ${field} MATCHES "^[A-Za-z0-9._+~-]+$" OR ${field} MATCHES "\\.\\.")
      __ocx_refuse(
        "the manifest row for ocx ${version} has a ${field} that is not one path segment"
        "fix the manifest"
      )
    endif()
  endforeach()
  if(NOT filename MATCHES "\\.(tar\\.gz|tar\\.xz|zip)$")
    __ocx_refuse(
      "the manifest row for ocx ${version} names an archive that is not .tar.gz, .tar.xz or .zip"
      "fix the manifest"
    )
  endif()
  set(archive_name "archive.${CMAKE_MATCH_1}")
  if(custom)
    get_property(snapshot GLOBAL PROPERTY __OCX_DIST_JSON)
    __ocx_find_row(known "${snapshot}" "${version}" "${target}")
    if(NOT known STREQUAL "")
      __ocx_field(known_sha "${known}" sha256)
      if(NOT known_sha STREQUAL row_sha)
        __ocx_refuse(
          "the manifest ${manifest_shown} lists ocx ${version} for ${target} with sha256 ${row_sha}, the embedded snapshot with ${known_sha}"
          "use a manifest that carries the published sha256 of every release the snapshot knows"
        )
      endif()
    endif()
  endif()

  # 4. The archive URL: a mirror moves the bytes and the hash stays the same.
  if(DEFINED mirror)
    string(REGEX REPLACE "#.*$" "" base "${mirror}")
    set(query "")
    string(FIND "${base}" "?" question)
    if(question GREATER -1)
      math(EXPR after "${question} + 1")
      string(SUBSTRING "${base}" ${after} -1 query)
      string(SUBSTRING "${base}" 0 ${question} base)
      set(query "?${query}")
    endif()
    string(REGEX REPLACE "/$" "" base "${base}")
    set(archive_url "${base}/${tag}/${filename}${query}")
  else()
    if(row_url STREQUAL "")
      __ocx_refuse(
        "the manifest row for ocx ${version} has no url"
        "fix the manifest, or set OCX_INSTALL_MIRROR_URL"
      )
    endif()
    __ocx_url_check("${row_url}" "the url of the manifest row for ocx ${version}")
    set(archive_url "${row_url}")
  endif()
  __ocx_url_display(archive_shown "${archive_url}")

  # One ensure at a time per cache. Staging is wiped here, so a file left by an
  # interrupted configure never reaches the install.
  file(MAKE_DIRECTORY "${cache_root}")
  file(LOCK "${cache_root}/.ensure.lock" GUARD FUNCTION TIMEOUT 300 RESULT_VARIABLE locked)
  if(NOT locked EQUAL 0)
    __ocx_refuse(
      "could not lock the ocx cache ${cache_root} (${locked})"
      "remove ${cache_root}/.ensure.lock if no other configure runs"
    )
  endif()
  __ocx_stage(staging "${cache_root}" "${version}-${target}")
  set(archive "${staging}/dl/${archive_name}")
  __ocx_fetch("${archive_url}" "${archive}" "the ocx archive" SHA256 "${row_sha}")

  # 5. List before extracting: plain members only, no absolute member, no `..`, the binary present.
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E tar tf "${archive}"
    RESULT_VARIABLE rc
    OUTPUT_VARIABLE listing
    ERROR_QUIET
    ENCODING UTF-8
    TIMEOUT 120
  )
  if(NOT rc STREQUAL "0")
    __ocx_refuse(
      "could not list the archive ${archive_shown} (${rc})"
      "check the manifest row; the archive is damaged or not a tar or zip"
    )
  endif()
  if(listing MATCHES ";")
    __ocx_refuse(
      "the archive ${archive_shown} has a member name with a semicolon"
      "use the official release archive"
    )
  endif()
  # Only regular files and directories: a link member (hard or symbolic) can point out of staging
  # and CMake 3.25 extracts a hard link to an absolute path as given. The type is the first column.
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E tar tvf "${archive}"
    RESULT_VARIABLE rc
    OUTPUT_VARIABLE verbose_listing
    ERROR_QUIET
    ENCODING UTF-8
    TIMEOUT 120
  )
  string(REPLACE "\r" "" verbose_listing "${verbose_listing}")
  if(
    NOT rc STREQUAL "0"
    OR NOT verbose_listing MATCHES "^[-d]"
    OR verbose_listing MATCHES "\n[^-d\n]"
  )
    __ocx_refuse(
      "the archive ${archive_shown} holds a member that is not a plain file or directory"
      "use the official release archive; nothing was extracted"
    )
  endif()
  string(REPLACE "\r" "" listing "${listing}")
  string(REPLACE "\n" ";" members "${listing}")
  set(nested "ocx-${target}/${exe}")
  set(found_nested "")
  set(found_flat "")
  foreach(member IN LISTS members)
    if(member STREQUAL "")
      continue()
    endif()
    string(REGEX REPLACE "^(\\./)+" "" name "${member}")
    string(REPLACE "\\" "/" name "${name}")
    if(name MATCHES "^/" OR name MATCHES "^[A-Za-z]:")
      __ocx_refuse(
        "the archive ${archive_shown} holds an absolute member"
        "use the official release archive; nothing was extracted"
      )
    endif()
    string(REPLACE "/" ";" segments "${name}")
    if(".." IN_LIST segments)
      __ocx_refuse(
        "the archive ${archive_shown} holds a member with a '..' segment"
        "use the official release archive; nothing was extracted"
      )
    endif()
    if(name STREQUAL nested)
      set(found_nested "${member}")
    elseif(name STREQUAL exe)
      set(found_flat "${member}")
    endif()
  endforeach()
  if(NOT found_nested STREQUAL "")
    set(member "${found_nested}")
  elseif(NOT found_flat STREQUAL "")
    set(member "${found_flat}")
  else()
    __ocx_refuse(
      "the archive ${archive_shown} holds neither ${nested} nor ${exe}"
      "check the manifest row; the archive is not an ocx release"
    )
  endif()

  # 6. Extract that one member, which must be a regular file.
  file(ARCHIVE_EXTRACT INPUT "${archive}" DESTINATION "${staging}/x" PATTERNS "${member}")
  string(REGEX REPLACE "^(\\./)+" "" name "${member}")
  set(extracted "${staging}/x/${name}")
  if(IS_SYMLINK "${extracted}")
    __ocx_refuse(
      "the ocx binary in ${archive_shown} is a symbolic link"
      "use the official release archive; nothing was installed"
    )
  endif()
  if(NOT EXISTS "${extracted}" OR IS_DIRECTORY "${extracted}")
    __ocx_refuse(
      "the ocx binary in ${archive_shown} is not a regular file"
      "use the official release archive; nothing was installed"
    )
  endif()
  file(RENAME "${extracted}" "${staging}/${exe}")
  file(REMOVE_RECURSE "${staging}/x" "${staging}/dl")
  if(NOT CMAKE_HOST_WIN32)
    file(
      CHMOD "${staging}/${exe}"
      PERMISSIONS
        OWNER_READ
        OWNER_WRITE
        OWNER_EXECUTE
        GROUP_READ
        GROUP_EXECUTE
        WORLD_READ
        WORLD_EXECUTE
    )
  endif()

  # 7. The staged binary must run and be the release the manifest named.
  set_property(GLOBAL PROPERTY __OCX_REQUIRE "${core}")
  __ocx_check(reason bin_core full "${staging}/${exe}")
  if(NOT reason STREQUAL "")
    __ocx_refuse(
      "the ocx downloaded from ${archive_shown} was rejected: ${reason}"
      "check that the manifest row for ocx ${version} points at that release; nothing was installed"
    )
  endif()
  file(SHA256 "${staging}/${exe}" binary_sha)
  __ocx_write_source(
    "${staging}"
    download
    "${full}"
    "${target}"
    "${binary_sha}"
    ", \"requested\": \"${version}\", \"archive\": \"${archive_shown}\", \"archive_sha256\": \"${row_sha}\", \"manifest\": \"${manifest_label}\""
  )
  __ocx_install(installed "${staging}" "${cache_root}" "${full}" "${target}" "${arg_FORCE}")
  set(${out} "${installed}" PARENT_SCOPE)
endfunction()

# --- Results ----------------------------------------------------------------

function(__ocx_publish path source core full)
  set_property(GLOBAL PROPERTY __OCX_RESOLVED TRUE)
  set_property(GLOBAL PROPERTY __OCX_EXECUTABLE "${path}")
  set_property(GLOBAL PROPERTY __OCX_SOURCE "${source}")
  set_property(GLOBAL PROPERTY __OCX_VERSION "${core}")
  set_property(GLOBAL PROPERTY __OCX_VERSION_FULL "${full}")
  get_property(rejected GLOBAL PROPERTY __OCX_REJECTED)
  message(VERBOSE "find_ocx: using ocx ${full} at ${path} (${source}); skipped:${rejected}")
  # Findocx.cmake creates the target itself, once the version request is met (CMK-MOD-08).
  get_property(defer GLOBAL PROPERTY __OCX_DEFER_TARGET)
  if(NOT CMAKE_SCRIPT_MODE_FILE AND NOT defer)
    if(NOT TARGET ocx::ocx)
      add_executable(ocx::ocx IMPORTED GLOBAL)
    endif()
    set_target_properties(ocx::ocx PROPERTIES IMPORTED_LOCATION "${path}")
  endif()
endfunction()

# <out> = the resolved binary; resolves on first use. Every later command
# calls this. Without a prior ocx_bootstrap() a download needs OCX_BOOTSTRAP=ON.
function(__ocx_binary out)
  get_property(resolved GLOBAL PROPERTY __OCX_RESOLVED)
  if(NOT resolved)
    __ocx_resolve()
  endif()
  get_property(path GLOBAL PROPERTY __OCX_EXECUTABLE)
  set(${out} "${path}" PARENT_SCOPE)
endfunction()

# --- Discovery --------------------------------------------------------------

function(__ocx_resolve)
  cmake_parse_arguments(PARSE_ARGV 0 arg "ALLOW_DOWNLOAD;FORCE;SOFT" "VERSION;TRIPLE" "")
  if(NOT "${arg_UNPARSED_ARGUMENTS}" STREQUAL "")
    __ocx_refuse(
      "__ocx_resolve: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}"
      "report this as a find_ocx bug"
    )
  endif()

  __ocx_knob(bootstrap OCX_BOOTSTRAP)
  set(download ${arg_ALLOW_DOWNLOAD})
  if(DEFINED bootstrap)
    if(bootstrap STREQUAL "ON")
      set(download TRUE)
    elseif(bootstrap STREQUAL "OFF")
      set(download FALSE)
    else()
      __ocx_refuse(
        "OCX_BOOTSTRAP is '${bootstrap}', which is neither ON nor OFF"
        "set OCX_BOOTSTRAP to ON or OFF, or unset it"
      )
    endif()
  endif()

  if(DEFINED arg_VERSION)
    set(require "${arg_VERSION}")
  else()
    __ocx_knob(require OCX_INSTALL_VERSION)
  endif()
  if(NOT DEFINED require)
    set(require "")
  elseif(NOT require MATCHES "^(latest|latest_next|[0-9][0-9A-Za-z.+-]*)$")
    __ocx_refuse(
      "the requested version '${require}' is not a version"
      "use X.Y.Z, latest or latest_next"
    )
  endif()
  set_property(GLOBAL PROPERTY __OCX_REQUIRE "${require}")
  set_property(GLOBAL PROPERTY __OCX_REJECTED "")

  __ocx_knob(force OCX_INSTALL_FORCE)
  if(DEFINED force)
    string(TOLOWER "${force}" force)
  endif()
  if(arg_FORCE OR (DEFINED force AND force MATCHES "^(1|true|yes)$"))
    set(force TRUE)
  else()
    set(force FALSE)
  endif()

  if(DEFINED arg_TRIPLE)
    if(NOT arg_TRIPLE MATCHES "^[A-Za-z0-9_][A-Za-z0-9_.-]*$" OR arg_TRIPLE MATCHES "\\.\\.")
      __ocx_refuse(
        "TRIPLE '${arg_TRIPLE}' is not a target triple"
        "pass a triple such as x86_64-unknown-linux-musl"
      )
    endif()
    set(target "${arg_TRIPLE}")
  else()
    __ocx_host_target(target)
  endif()
  __ocx_cache_root(cache_root)
  __ocx_exe_name(exe)

  # The CA bundle belongs to every ocx call, not only to this module's downloads.
  __ocx_knob(ca OCX_INSTALL_CA_BUNDLE)
  if(DEFINED ca)
    if(ca MATCHES ";" OR NOT EXISTS "${ca}" OR IS_DIRECTORY "${ca}")
      __ocx_refuse(
        "OCX_INSTALL_CA_BUNDLE=${ca} is not a file"
        "point it at a PEM file of CA certificates"
      )
    endif()
    # The command layer hands the bundle to ocx; the process environment stays as it is.
    __ocx_knob(extra_ca OCX_EXTRA_CA_CERTS)
    if(NOT DEFINED extra_ca)
      set_property(GLOBAL PROPERTY __OCX_EXTRA_CA_CERTS "${ca}")
    endif()
  endif()

  # 1. OCX_EXECUTABLE
  __ocx_knob(explicit OCX_EXECUTABLE)
  if(DEFINED explicit)
    __ocx_check(reason core full "${explicit}")
    if(NOT reason STREQUAL "")
      __ocx_refuse(
        "OCX_EXECUTABLE=${explicit} was rejected: ${reason}"
        "point OCX_EXECUTABLE at a working ocx 0.7.0 or newer, or drop it (cmake -UOCX_EXECUTABLE clears a cached value, unset OCX_EXECUTABLE the environment's)"
      )
    endif()
    __ocx_publish("${explicit}" explicit "${core}" "${full}")
    return()
  endif()

  # 2. OCX_INSTALL_BINARY + OCX_INSTALL_BINARY_SHA256
  __ocx_knob(binary OCX_INSTALL_BINARY)
  __ocx_knob(binary_sha OCX_INSTALL_BINARY_SHA256)
  if(DEFINED binary OR DEFINED binary_sha)
    if(NOT DEFINED binary OR NOT DEFINED binary_sha)
      __ocx_refuse(
        "OCX_INSTALL_BINARY and OCX_INSTALL_BINARY_SHA256 must be set together"
        "set both, or neither"
      )
    endif()
    if(NOT IS_ABSOLUTE "${binary}")
      __ocx_refuse(
        "OCX_INSTALL_BINARY=${binary} is not an absolute path"
        "give the absolute path of the ocx binary"
      )
    endif()
    string(LENGTH "${binary_sha}" sha_length)
    if(NOT binary_sha MATCHES "^[0-9a-f]+$" OR NOT sha_length EQUAL 64)
      __ocx_refuse(
        "OCX_INSTALL_BINARY_SHA256 is not 64 lowercase hex digits"
        "pass the lowercase sha256 of ${binary}"
      )
    endif()
    get_filename_component(ext "${binary}" LAST_EXT)
    string(TOLOWER "${ext}" ext)
    if(ext STREQUAL ".bat" OR ext STREQUAL ".cmd")
      __ocx_refuse(
        "OCX_INSTALL_BINARY=${binary} is a ${ext} script, not a binary"
        "point it at the ocx executable"
      )
    endif()
    if(NOT EXISTS "${binary}" OR IS_DIRECTORY "${binary}")
      __ocx_refuse(
        "OCX_INSTALL_BINARY=${binary} does not exist"
        "give the path of an existing ocx binary"
      )
    endif()
    if(cache_root STREQUAL "" OR target STREQUAL "")
      __ocx_refuse(
        "cannot install OCX_INSTALL_BINARY: this host has no ocx cache directory or release target"
        "set OCX_BOOTSTRAP_CACHE, or use OCX_EXECUTABLE"
      )
    endif()
    # The same lock as a download: parallel configures share one staging directory per hash.
    file(MAKE_DIRECTORY "${cache_root}")
    file(LOCK "${cache_root}/.ensure.lock" GUARD FUNCTION TIMEOUT 300 RESULT_VARIABLE locked)
    if(NOT locked EQUAL 0)
      __ocx_refuse(
        "could not lock the ocx cache ${cache_root} (${locked})"
        "remove ${cache_root}/.ensure.lock if no other configure runs"
      )
    endif()
    __ocx_stage(staging "${cache_root}" "binary-${binary_sha}")
    file(COPY_FILE "${binary}" "${staging}/${exe}" RESULT copied)
    if(NOT copied STREQUAL "0")
      __ocx_refuse(
        "could not copy ${binary} to staging (${copied})"
        "check that ${cache_root} is writable"
      )
    endif()
    if(NOT CMAKE_HOST_WIN32)
      file(
        CHMOD "${staging}/${exe}"
        PERMISSIONS
          OWNER_READ
          OWNER_WRITE
          OWNER_EXECUTE
          GROUP_READ
          GROUP_EXECUTE
          WORLD_READ
          WORLD_EXECUTE
      )
    endif()
    file(SHA256 "${staging}/${exe}" actual)
    if(NOT actual STREQUAL binary_sha)
      __ocx_refuse(
        "sha256 of ${binary} is ${actual}, not the ${binary_sha} given"
        "pass the sha256 of the file you trust"
      )
    endif()
    __ocx_check(reason core full "${staging}/${exe}")
    if(NOT reason STREQUAL "")
      __ocx_refuse(
        "OCX_INSTALL_BINARY=${binary} was rejected: ${reason}"
        "pass an ocx 0.7.0 or newer"
      )
    endif()
    __ocx_write_source("${staging}" binary "${full}" "${target}" "${actual}")
    __ocx_install(installed "${staging}" "${cache_root}" "${full}" "${target}")
    __ocx_check(reason core full "${installed}")
    if(NOT reason STREQUAL "")
      __ocx_refuse(
        "the installed copy ${installed} was rejected: ${reason}"
        "remove ${cache_root}/${full} and configure again"
      )
    endif()
    __ocx_publish("${installed}" binary "${core}" "${full}")
    return()
  endif()

  if(NOT force)
    # 3. OCX_BINARY_PIN
    if(NOT "$ENV{OCX_BINARY_PIN}" STREQUAL "")
      __ocx_check(reason core full "$ENV{OCX_BINARY_PIN}")
      if(NOT reason STREQUAL "")
        __ocx_refuse(
          "OCX_BINARY_PIN=$ENV{OCX_BINARY_PIN} was rejected: ${reason}. The pin is inherited from an outer ocx"
          "pass -DOCX_EXECUTABLE=<ocx>, which outranks the pin, or run unset OCX_BINARY_PIN"
        )
      endif()
      __ocx_publish("$ENV{OCX_BINARY_PIN}" pin "${core}" "${full}")
      return()
    endif()

    # 4. PATH
    file(TO_CMAKE_PATH "$ENV{PATH}" path_entries)
    set(dirs "")
    foreach(dir IN LISTS path_entries)
      if(NOT dir STREQUAL "" AND IS_ABSOLUTE "${dir}")
        list(APPEND dirs "${dir}")
      endif()
    endforeach()
    if(NOT dirs STREQUAL "")
      unset(on_path)
      find_program(
        on_path
        NAMES ocx
        PATHS ${dirs}
        NO_DEFAULT_PATH
        NO_CMAKE_FIND_ROOT_PATH
        NO_CACHE
        VALIDATOR __ocx_validate
      )
      if(on_path)
        __ocx_check(reason core full "${on_path}")
        __ocx_publish("${on_path}" path "${core}" "${full}")
        return()
      endif()
    endif()

    # 5. the module's own cache
    if(NOT cache_root STREQUAL "" AND NOT target STREQUAL "")
      file(GLOB entries LIST_DIRECTORIES true RELATIVE "${cache_root}" "${cache_root}/*")
      list(FILTER entries INCLUDE REGEX "^[0-9]")
      # Sort key <core>|<1 release, 0 prerelease>|<entry>: a release outranks its own prerelease.
      set(keyed "")
      foreach(entry IN LISTS entries)
        string(REGEX REPLACE "[-+].*$" "" entry_core "${entry}")
        if(entry STREQUAL entry_core)
          list(APPEND keyed "${entry_core}|1|${entry}")
        else()
          list(APPEND keyed "${entry_core}|0|${entry}")
        endif()
      endforeach()
      list(SORT keyed COMPARE NATURAL ORDER DESCENDING)
      string(REGEX REPLACE "[^|;]*\\|[01]\\|" "" entries "${keyed}")
      foreach(entry IN LISTS entries)
        set(candidate "${cache_root}/${entry}/${target}/${exe}")
        if(NOT EXISTS "${candidate}")
          continue()
        endif()
        set(source_json "${cache_root}/${entry}/${target}/source.json")
        set(recorded "")
        if(EXISTS "${source_json}")
          file(READ "${source_json}" record)
          string(JSON recorded ERROR_VARIABLE err GET "${record}" binary_sha256)
          if(err)
            set(recorded "")
          endif()
        endif()
        file(SHA256 "${candidate}" actual)
        if(NOT actual STREQUAL recorded)
          __ocx_skip(
            "${candidate}: sha256 differs from its source.json, the cache entry is damaged"
          )
          continue()
        endif()
        __ocx_check(reason core full "${candidate}")
        if(NOT reason STREQUAL "")
          __ocx_skip("${candidate}: ${reason}")
          continue()
        endif()
        __ocx_publish("${candidate}" cache "${core}" "${full}")
        return()
      endforeach()
    endif()
  endif()

  # 6. download
  if(download)
    if(cache_root STREQUAL "" OR target STREQUAL "")
      __ocx_refuse(
        "cannot download ocx: this host has no cache directory or release target"
        "set OCX_BOOTSTRAP_CACHE and pass TRIPLE, or use OCX_EXECUTABLE"
      )
    endif()
    set(
      forward
      TARGET
      "${target}"
      CACHE_ROOT
      "${cache_root}"
      VERSION
      "${require}"
    )
    if(force)
      list(APPEND forward FORCE)
    endif()
    __ocx_ensure(downloaded ${forward})
    __ocx_check(reason core full "${downloaded}")
    if(NOT reason STREQUAL "")
      __ocx_refuse(
        "the downloaded ocx ${downloaded} was rejected: ${reason}"
        "report this as a find_ocx bug"
      )
    endif()
    __ocx_publish("${downloaded}" download "${core}" "${full}")
    return()
  endif()

  get_property(rejected GLOBAL PROPERTY __OCX_REJECTED)
  if("${rejected}" STREQUAL "")
    set(what "no usable ocx found, nothing on PATH or in the cache")
  else()
    set(what "no usable ocx found, rejected:${rejected}\n")
  endif()
  if(DEFINED bootstrap AND bootstrap STREQUAL "OFF")
    set(
      fix
      "set OCX_EXECUTABLE or put ocx 0.7.0 or newer on PATH, because OCX_BOOTSTRAP=OFF forbids the download"
    )
  else()
    set(fix "add ocx_bootstrap() to the project, or pass -DOCX_BOOTSTRAP=ON, or set OCX_EXECUTABLE")
  endif()
  # SOFT (Findocx.cmake): nothing found and no download permission is not an error here.
  if(arg_SOFT)
    set_property(GLOBAL PROPERTY __OCX_NOT_FOUND "find_ocx: ${what}. Fix: ${fix}.")
    return()
  endif()
  __ocx_refuse("${what}" "${fix}")
endfunction()

# <out> = TRUE when a usable ocx is resolved, else FALSE with the reason in the
# GLOBAL property __OCX_NOT_FOUND. Rejected explicit instructions (rows 1 to 3) stay fatal, and so
# does a permitted download that fails: only "found nothing, may not download" is soft.
function(__ocx_find out)
  get_property(resolved GLOBAL PROPERTY __OCX_RESOLVED)
  if(NOT resolved)
    set_property(GLOBAL PROPERTY __OCX_NOT_FOUND "")
    set_property(GLOBAL PROPERTY __OCX_DEFER_TARGET TRUE)
    __ocx_resolve(SOFT)
    set_property(GLOBAL PROPERTY __OCX_DEFER_TARGET FALSE)
    get_property(resolved GLOBAL PROPERTY __OCX_RESOLVED)
  endif()
  if(resolved)
    set(${out} TRUE PARENT_SCOPE)
  else()
    set(${out} FALSE PARENT_SCOPE)
  endif()
endfunction()

# --- Commands ---------------------------------------------------------------

function(ocx_bootstrap)
  cmake_parse_arguments(PARSE_ARGV 0 arg "FORCE" "VERSION;TRIPLE" "")
  if(NOT "${arg_UNPARSED_ARGUMENTS}" STREQUAL "")
    __ocx_refuse(
      "ocx_bootstrap: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}"
      "use ocx_bootstrap([VERSION <v>] [TRIPLE <t>] [FORCE])"
    )
  endif()
  if(arg_KEYWORDS_MISSING_VALUES)
    __ocx_refuse(
      "ocx_bootstrap: missing value for ${arg_KEYWORDS_MISSING_VALUES}"
      "give the keyword a value"
    )
  endif()
  foreach(keyword VERSION TRIPLE)
    if(DEFINED arg_${keyword} AND arg_${keyword} STREQUAL "")
      __ocx_refuse(
        "ocx_bootstrap: ${keyword} is empty"
        "a variable passed to ${keyword} is probably unset"
      )
    endif()
  endforeach()

  get_property(resolved GLOBAL PROPERTY __OCX_RESOLVED)
  if(resolved AND NOT arg_FORCE)
    get_property(core GLOBAL PROPERTY __OCX_VERSION)
    get_property(full GLOBAL PROPERTY __OCX_VERSION_FULL)
    if(
      DEFINED arg_VERSION
      AND NOT "${arg_VERSION}" STREQUAL "${core}"
      AND NOT "${arg_VERSION}" STREQUAL "${full}"
    )
      __ocx_refuse(
        "ocx ${full} is already resolved, not the requested ${arg_VERSION}"
        "pass FORCE, or ask for ${core}"
      )
    endif()
  else()
    set(forward ALLOW_DOWNLOAD)
    foreach(keyword VERSION TRIPLE)
      if(DEFINED arg_${keyword})
        list(APPEND forward ${keyword} "${arg_${keyword}}")
      endif()
    endforeach()
    if(arg_FORCE)
      list(APPEND forward FORCE)
    endif()
    __ocx_resolve(${forward})
  endif()

  get_property(path GLOBAL PROPERTY __OCX_EXECUTABLE)
  get_property(core GLOBAL PROPERTY __OCX_VERSION)
  get_property(full GLOBAL PROPERTY __OCX_VERSION_FULL)
  get_property(source GLOBAL PROPERTY __OCX_SOURCE)
  set(ocx_EXECUTABLE "${path}" PARENT_SCOPE)
  set(ocx_VERSION "${core}" PARENT_SCOPE)
  set(ocx_VERSION_FULL "${full}" PARENT_SCOPE)
  set(ocx_SOURCE "${source}" PARENT_SCOPE)
endfunction()

# Later steps add their commands here (ocx_project, ocx_package, ocx_policy).

cmake_policy(POP)

# Later steps add the `cmake -P ocx.cmake` self-update here.
