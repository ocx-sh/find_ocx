# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

#[=[.rst:
ocx
---

Overview
^^^^^^^^

CMake support for `OCX <https://ocx.sh>`_, the OCI-backed package manager.
The module finds or provisions the ``ocx`` binary and hands all package work to it.
It needs ocx 0.7.0 or later and holds no OCX logic of its own.

Vendor ``ocx.cmake`` together with ``Findocx.cmake`` into your project, for example into ``cmake/``.
``include(ocx)`` defines commands and has no side effect.
The binary is resolved by the first command that needs it.

.. code-block:: cmake

  include(ocx)
  ocx_bootstrap()
  message(STATUS "ocx ${ocx_VERSION} at ${ocx_EXECUTABLE} (${ocx_SOURCE})")

The module downloads ocx itself only when the project asks, with :command:`ocx_bootstrap` or ``OCX_BOOTSTRAP=ON``.
It never downloads a tool or a package.
ocx installs them into its own store when the build first uses them.
``TARGETS``, ``ROOT`` and the commands before ``project()`` install at configure instead.

The module forces no mode, and verification is off only after :command:`ocx_policy`.
The sha256 of the release manifest row is the security boundary of a download.
A mirror can move the bytes and never alter them.

Find the CLI
^^^^^^^^^^^^

Every candidate must pass a handshake.
``ocx --format json version`` exits 0, reports a version of 0.7.0 or later, and reports the contract numbers this module was written against.
The module takes the first source that passes.
A source that is set but rejected is a configure error.
The exceptions are ``PATH`` and the cache, where a rejected candidate is skipped and listed in the final error.

1. :variable:`OCX_EXECUTABLE`
2. :variable:`OCX_INSTALL_BINARY` with :variable:`OCX_INSTALL_BINARY_SHA256`
3. ``OCX_BINARY_PIN`` from the environment, which every ocx process sets for its children
4. the first ``ocx`` in an absolute ``PATH`` entry that passes
5. the module's own cache, highest version first
6. a download, only when permitted

Row 5 ranks a release above its own prerelease.
A ``.bat`` or ``.cmd`` file is refused in every row.
Resolved state lives in global properties and never in ``CMakeCache.txt``.

A download checks the sha256 of the archive with ``file(SHA256)`` between download and use, not with ``EXPECTED_HASH``.
``EXPECTED_HASH`` marks the whole configure failed after a retried 5xx.
The manifest row, or a ``<sha256>.json`` name, is the trust root.
A download makes up to three attempts and waits 1 s, then 2 s, after a refused connection, a timeout or HTTP 408, 429 or 5xx.
A redirect to plain ``http`` or to any scheme but ``https`` refuses the transfer, and a version below 0.7.0 is not downloaded.

When no row yields a usable ocx and no download is permitted, the refusal lists every rejected candidate.
Its fix reads ``add ocx_bootstrap() to the project, or pass -DOCX_BOOTSTRAP=ON, or set OCX_EXECUTABLE``.
Under ``OCX_BOOTSTRAP=OFF`` it reads ``set OCX_EXECUTABLE or put ocx 0.7.0 or newer on PATH``.

Variables
^^^^^^^^^

A CMake variable wins over the environment variable of the same name.
An empty value counts as unset, except where an entry says otherwise.

.. variable:: OCX_EXECUTABLE

  Absolute path of the ocx binary to use.
  A rejected value is an error with no fallback.
  A stale cached value from an earlier build tree is cleared with ``cmake -UOCX_EXECUTABLE``.

.. variable:: OCX_INSTALL_BINARY

  Absolute path of an ocx binary that the module installs into its cache and runs.
  Set it together with :variable:`OCX_INSTALL_BINARY_SHA256`, or set neither.
  The module copies the file into its cache, checks the copy against the hash, and runs the copy.

.. variable:: OCX_INSTALL_BINARY_SHA256

  The 64-digit lowercase sha256 of the file named by :variable:`OCX_INSTALL_BINARY`.
  A copy with another hash is refused.

.. variable:: OCX_BINARY_PIN

  Environment only: a CMake variable of this name is not read.
  Every ocx process sets it for its children.
  A configure started under ``ocx exec`` therefore finds that ocx, after ``OCX_EXECUTABLE`` and ``OCX_INSTALL_BINARY`` in the order of :command:`ocx_bootstrap`.
  A value that fails the handshake is an error.
  The fix names ``-DOCX_EXECUTABLE=<ocx>``, which outranks the pin, or ``unset OCX_BINARY_PIN``.

.. variable:: OCX_INSTALL_VERSION

  The ocx version the project needs.
  The default is no requirement.
  ``X.Y.Z`` must equal the version of the binary without its prerelease suffix.
  The full version string, prerelease included, is accepted too.
  ``latest`` and ``latest_next`` can only be met by a download, and any other value is refused.

  A download without a requirement fetches the version this module pins in its snapshot.
  For a manifest named by :variable:`OCX_INSTALL_DIST_URL` it fetches the ``latest`` entry.

.. variable:: OCX_BOOTSTRAP

  ``ON`` permits a download, ``OFF`` forbids it even when :command:`ocx_bootstrap` is called.
  Any other value is an error.
  ``ALWAYS`` of 0.4 is refused, and the message names ``ocx_bootstrap(FORCE)`` and ``OCX_INSTALL_FORCE``.
  The default is unset, so the module downloads only when :command:`ocx_bootstrap` is called.

.. variable:: OCX_BOOTSTRAP_CACHE

  Cache root.
  The default is ``%LOCALAPPDATA%`` on Windows, ``~/Library/Caches`` on macOS, else ``$XDG_CACHE_HOME`` or ``~/.cache``.
  The module keeps its files in ``find_ocx/v1`` below the root.
  It must be an absolute path without a semicolon.

.. variable:: OCX_INSTALL_DIST_URL

  Manifest to download from instead of the snapshot embedded in this module.
  ``https`` only, and no user name or password: the value is refused when it holds an ``@``.
  A ``file://`` URL of 0.4 is refused, and the message names ``OCX_INSTALL_BINARY`` for a local ocx.
  Name the file ``<sha256>.json`` to pin its content.
  Any other name is checked by TLS alone and warns.

.. variable:: OCX_INSTALL_MIRROR_URL

  Base URL that serves ``<tag>/<filename>`` of every release, in place of the URL in the manifest row.
  The sha256 of the manifest row still decides what is accepted, so a mirror can move the bytes and never alter them.
  ``https`` only, no ``@``.

  The mirror must allow anonymous read, because the module sends no credentials.
  A mirror locked down later fails like a network error.

.. variable:: OCX_INSTALL_CA_BUNDLE

  PEM file of CA certificates for the TLS checks of a download.
  A value that is no file is refused.
  Unless :variable:`OCX_EXTRA_CA_CERTS` is set, every ocx call gets it as ``OCX_EXTRA_CA_CERTS``.

.. variable:: OCX_INSTALL_FORCE

  ``1``, ``true`` or ``yes`` in any case does what ``FORCE`` of :command:`ocx_bootstrap` does.
  The inherited pin, ``PATH`` and the cache are skipped, and a download replaces its cache entry instead of reusing it.

Install the CLI
^^^^^^^^^^^^^^^

.. command:: ocx_bootstrap

  Resolves ocx at the call and permits a download, unless :variable:`OCX_BOOTSTRAP` is ``OFF``.

  .. signature::
    ocx_bootstrap([VERSION <version>] [TRIPLE <target-triple>] [FORCE])
    :target: ocx_bootstrap
    :break: verbatim

  ``VERSION``
    Same as :variable:`OCX_INSTALL_VERSION`, and it wins over it.

  ``TRIPLE``
    Release target of a download instead of the host's, for example ``x86_64-unknown-linux-musl``.
    The default is the host's own target.

  ``FORCE``
    Skip rows 3 to 5, and replace a cache entry instead of reusing it.

  Sets ``ocx_EXECUTABLE``, ``ocx_VERSION`` (``X.Y.Z``), ``ocx_VERSION_FULL`` and ``ocx_SOURCE`` in the caller's scope.
  ``ocx_SOURCE`` is ``explicit``, ``binary``, ``pin``, ``path``, ``cache`` or ``download``.
  In a project it also creates the imported target ``ocx::ocx``, and under ``cmake -P`` it creates no target.

  Once ocx is resolved, a second call only sets the variables again.
  A ``VERSION`` that differs from the resolved one is then refused, unless ``FORCE`` is given.

Run the tools of a project or a package
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

The commands :command:`ocx_project` and :command:`ocx_package` hand the packages to ocx.
The module forces no mode.
The caller chooses lazy, offline, frozen or pinned through ``ocx.toml``, the environment or an argument.
Otherwise ocx's own default applies.
The module never writes a lock and never calls ``ocx lock``, ``ocx pull`` or ``ocx install``.

.. command:: ocx_project

  Runs the tools of an ocx project through ocx, and optionally makes them imported targets.
  It needs the project file and its ``ocx.lock``, and never writes either.

  .. signature::
    ocx_project(<name> [FILE <ocx.toml|dir>] [GROUPS <group>...] [TOOLS <tool>...] [TARGETS] [LAZY_MODE <mode>] [EXEC_OPTIONS <option>...])
    :target: ocx_project
    :break: verbatim

  ``<name>``
    Names the prefix ``<name>_EXEC`` and the targets ``<name>::<tool>``.
    It is letters, digits and ``_`` and starts with a letter.
    ``ocx`` is refused, because the bootstrap owns it.

  ``FILE``
    The project file or its directory.
    The default is ``ocx.toml`` in the current source directory.
    The lock is the ``ocx.lock`` beside it.

  ``GROUPS``
    Groups to select.
    ocx selects ``default`` when there are none.

  ``TOOLS``
    Without ``TARGETS``, names that must be bindings of the selected groups.
    With ``TARGETS``, the executable names that become targets.
    The default is every binding or executable.
    It filters the result and never the install.

  ``TARGETS``
    Also create the imported targets, see the target form.

  ``LAZY_MODE``
    Passed verbatim as ``--lazy-mode <mode>``.
    Without it the module passes nothing.
    ocx then applies ``OCX_LAZY_MODE``, the project file or its own default.

  ``EXEC_OPTIONS``
    Flags of ``ocx exec``, for example ``--pinned`` or ``--clean``.
    They apply to the exec form only.

.. command:: ocx_package

  Runs packages named by identifier, with no project file, and optionally makes them imported targets or a ``find_package`` root.

  .. signature::
    ocx_package(<name> PACKAGES <id>... [TOOLS <tool>...] [TARGETS] [ROOT] [PLATFORM <platform>] [LAZY_MODE <mode>] [EXEC_OPTIONS <option>...])
    :target: ocx_package
    :break: verbatim

  ``<name>``
    As for :command:`ocx_project`.

  ``PACKAGES``
    One or more package identifiers, passed to ocx as given.
    The keyword is required.

  ``TOOLS``
    As for :command:`ocx_project` with ``TARGETS``, and it needs ``TARGETS``.

  ``TARGETS``, ``LAZY_MODE``, ``EXEC_OPTIONS``
    As for :command:`ocx_project`, see the exec form and the target form there.
    ``EXEC_OPTIONS`` are flags of ``ocx package exec``.

  ``ROOT``
    Sets ``<name>_ROOT`` for :command:`find_package`, see below.

  ``PLATFORM``
    Passed verbatim as ``-p <platform>`` and needs ``ROOT``.
    ocx matches it against the platforms the package publishes.
    A package built per libc is named like ``linux/arm64+libc.musl``.
    The default is the host's platform.

  ``package exec`` and ``package env`` do not read a project, so the prefix has no ``OCX_NO_PROJECT``.

.. command:: ocx_policy

  Sets the verification policy of every ocx process that the commands start.

  .. signature::
    ocx_policy([ALLOW_UNVERIFIED] [ALLOW_YANKED])
    :target: ocx_policy
    :break: verbatim

  ``ALLOW_UNVERIFIED``
    Sets ``OCX_NO_VERIFY=1``, which opts out of signature verification.

  ``ALLOW_YANKED``
    Sets ``OCX_ALLOW_YANKED=1``, which lets ocx use a yanked package.

  This is the only way ``OCX_NO_VERIFY`` and ``OCX_ALLOW_YANKED`` reach ocx.
  Without the call, and for each keyword not given, an ambient value of that variable is removed.
  It is removed from the environment of every ocx process these commands start.
  The call applies to the commands that follow it, in every directory.
  Calling it again with fewer keywords withdraws the others.

The exec form
""""""""""""

Every call sets ``<name>_EXEC``, a CMake list that is a command prefix, in the caller's scope and in a global property:

.. code-block:: cmake

  ocx_project(dev GROUPS codegen)
  add_custom_command(OUTPUT api.pb.cc
    COMMAND ${dev_EXEC} protoc --cpp_out=${CMAKE_CURRENT_BINARY_DIR} api.proto
    DEPENDS api.proto VERBATIM)

It reads ``cmake -E env <entries> -- <ocx> <OCX_ARGS> --project <file> exec <group flags> <lazy flag> <EXEC_OPTIONS> --``.
For packages it reads ``... package exec <lazy flag> <EXEC_OPTIONS> <ids> --``.
``<lazy flag>`` is ``--lazy-mode <mode>`` when ``LAZY_MODE`` is given and nothing otherwise.
It works in ``add_custom_command``, ``add_custom_target``, ``add_test``, ``execute_process`` and under ``cmake -P``.

Configure moves no package bytes: the first build that uses a tool installs it through ocx.
At configure a project costs one ``ocx status`` per project file.
It refuses a lock that is not current, a group the project does not have and a tool that is no binding.
``ocx.toml`` and ``ocx.lock`` are watched, so editing either reruns configure.
An ``ocx.lock`` created later needs a manual reconfigure.

.. command:: ocx_get_exec

  Reads the exec prefix of a project or package call made in another directory.

  .. signature::
    ocx_get_exec(<out-var> <name>)
    :target: ocx_get_exec
    :break: verbatim

  Reads the prefix of ``<name>`` in any directory.
  A ``<name>`` that no :command:`ocx_project` or :command:`ocx_package` call has set is refused.
  The same value is in the global property ``OCX_EXEC_<name>``.
  The property is global, so when two directories call the same ``<name>`` the last call wins here.
  The variable ``<name>_EXEC`` stays per directory.

The entries of the prefix are:

* ``OCX_BINARY_PIN=<ocx>``
* ``OCX_NO_PROJECT=1``, for :command:`ocx_project` only
* the build-tool defaults :variable:`OCX_NO_CONSENT`, :variable:`OCX_NO_UPDATE_CHECK`, :variable:`OCX_SELF_UPDATE` and :variable:`OCX_NO_CONFIG_REFRESH`
* ``OCX_EXTRA_CA_CERTS=<bundle>``, when :variable:`OCX_INSTALL_CA_BUNDLE` was used
* the verification entries of :command:`ocx_policy`

A CMake variable of the same name replaces a default, and an empty one drops it.
A default the build's environment already sets is left to the environment: the module writes no entry for it.
Everything else is inherited from the build's environment untouched.
That covers credentials, proxies, ``OCX_HOME``, mirrors, ``OCX_LAZY_MODE`` and ``OCX_OFFLINE``.
The module sets none of ``OCX_HOME``, ``OCX_LAZY_MODE`` or ``OCX_OFFLINE``, so the caller's choice of store, lazy mode and offline mode reaches ocx unchanged.

.. variable:: OCX_ARGS

  A list of root flags for every ocx call, for example ``--offline``, ``--frozen`` or ``--index;<dir>``.
  The default is empty.
  A CMake variable wins over the environment variable, so a preset can set it.
  The environment value is a CMake list too.
  Write ``OCX_ARGS="--offline;--frozen"``, because a space makes one argument and ocx refuses it.

  The value is read at configure and written into the generated build files.
  A later change to the environment does not reach the build.
  A flag that silences the report, such as ``--quiet``, is refused at the ``status`` call.

.. variable:: OCX_EXTRA_CA_CERTS

  PEM file of CA certificates that ocx reads for its own TLS connections.
  Unless it is set, as a CMake variable or in the environment, every ocx call gets the bundle of :variable:`OCX_INSTALL_CA_BUNDLE` under this name.
  A CMake variable with a value is forwarded to every ocx call as given, and it holds no ``;``.
  A defined, empty CMake variable (``-DOCX_EXTRA_CA_CERTS=``) makes the module forward nothing.
  ocx refuses a bundle over its own size cap, see the errors of :command:`ocx_project`.

.. variable:: OCX_NO_CONSENT

  Build-tool default ``1`` for every ocx process the commands start.
  ocx then stamps no shell-activation consent for the project when it runs ``exec``, ``pull`` or ``lock``.
  A CMake variable of this name replaces the value, and an empty one drops the entry.
  A value in the build's environment is left to the environment, and the module writes no entry.

.. variable:: OCX_NO_UPDATE_CHECK

  Build-tool default ``1`` for every ocx process the commands start.
  It is ocx's kill switch for the background checks for a new release and for a moved tag of a locked tool.
  A CMake variable replaces the value and an empty one drops the entry, as for :variable:`OCX_NO_CONSENT`.

.. variable:: OCX_SELF_UPDATE

  Build-tool default ``manual`` for every ocx process the commands start.
  ocx's own default ``notify`` prints a notice, ``apply`` installs an update after the command, and ``manual`` never checks.
  So a build never replaces the binary this module chose.
  ocx takes lower case only and exits 78 on another value.
  A CMake variable replaces the value and an empty one drops the entry, as for :variable:`OCX_NO_CONSENT`.

.. variable:: OCX_NO_CONFIG_REFRESH

  Build-tool default ``1`` for every ocx process the commands start, ocx's kill switch for the background refresh of its managed configuration.
  An explicit ``ocx config update`` still works.
  A CMake variable replaces the value and an empty one drops the entry, as for :variable:`OCX_NO_CONSENT`.

.. variable:: OCX_NO_VERIFY

  ocx's switch that opts out of signature verification.
  The module never passes an ambient value to ocx.
  Only ``ocx_policy(ALLOW_UNVERIFIED)`` sets it, see :command:`ocx_policy`.

.. variable:: OCX_ALLOW_YANKED

  ocx's switch that lets it use a yanked package.
  The module never passes an ambient value to ocx.
  Only ``ocx_policy(ALLOW_YANKED)`` sets it, see :command:`ocx_policy`.

The module validates none of ``OCX_ARGS``, ``EXEC_OPTIONS`` or ``LAZY_MODE``: ocx does.
A value that contains ``;`` is refused, because the prefix is a CMake list.
That check sees whole arguments, so it cannot see inside the elements of ``OCX_ARGS``.

The target form
"""""""""""""""

``TARGETS`` runs one ``ocx env`` at configure, which installs unless the caller's lazy choice defers.
For packages it runs ``ocx package env``.
Each name in ``binaries`` and ``entrypoints`` of the report is located in the reported ``PATH`` rows.
It becomes the imported executable ``<name>::<tool>``.
A target runs the file directly, with no composed environment.

For a project, ocx writes ``<project>/.ocx/toolchain/`` on this call, as it does for any project user.
``OCX_TOOLCHAIN_DIR`` moves it, for example for a read-only source tree.

When a package is deferred, or is an entry-point package, the file is a shim that starts ocx.
One warning per configure says so, whichever name raises it first.
The shim needs ``OCX_BINARY_PIN`` or ocx on ``PATH``, and the same ``OCX_HOME``, at build time.
The exec form needs neither.

A shim starts ocx with the build's raw environment, so ``ocx_policy()`` does not govern it.
An ambient ``OCX_NO_VERIFY`` or ``OCX_ALLOW_YANKED`` reaches it, and the build-tool defaults do not.

The imported target is global.
A second call with the same ``<name>`` that finds a different file for a tool is refused, and the first call stays in force.
Under ``cmake -P`` there are no targets, and ``TARGETS`` and ``ROOT`` are refused.

``ROOT``
""""""""

``ROOT`` of :command:`ocx_package` sets the cache entry ``<name>_ROOT`` to the prefixes of the package.
A later ``find_package(<name>)`` then searches it.
The prefixes are the ``CMAKE_PREFIX_PATH`` rows as given.
For each ``PATH`` row the prefix is its parent when the last segment is ``bin``, and the row itself otherwise.
That is a heuristic for CMake's own Find modules such as ``Python3``.

CMake reads ``<name>_ROOT`` only under policy CMP0074 NEW, which ``cmake_minimum_required(VERSION 3.12)`` or above sets.

``<name>_DIR`` is dropped from the cache when the value changes.
A deferred package has no content, so ``ROOT`` then refuses.
Pass ``LAZY_MODE never`` on the call or change the package's own setting.

Errors
""""""

Every refusal of the module reads ``find_ocx: <what>. Fix: <fix>.`` and stops the configure.
A failing ocx call at configure is a refusal of the form ``ocx <word> exited <code> (<detail>): <message>``.
The ``<message>`` is ocx's own text.
The module branches on the exit code and the detail slug only, and never retries an ocx call.
Only four cases get a fix of their own:

* ``lock_missing`` and ``lock_stale``: ``run: ocx --project <dir> lock``.
* Exit 75, tagged ``transient, run again``: run the configure again.
* Exit 74 with an ``extra_ca_`` detail: pass an empty :variable:`OCX_EXTRA_CA_CERTS`, or a smaller bundle.
* Anything else: ``fix the cause ocx names above, then configure again``.

ocx refuses a CA bundle over a size cap of its own, with exit 74 and the detail ``extra_ca_unreadable``.
Then every ocx call fails, and the module does not know the cap.

A call that does not finish in its limit is refused.
The limit is 120 s for ``ocx status`` and 1800 s for ``ocx env`` and ``ocx package env``.
The module checks a lock before it uses it and refuses one that is not current, with the fix ``run: ocx --project <dir> lock``.
The message reads ``the lock beside <file> is stale: ocx.toml changed after it was locked``, or ``<file> has no usable ocx.lock``.

A keyword with no value is refused: ``FILE``, ``LAZY_MODE``, ``PLATFORM`` and ``PACKAGES``.
A list that expands to nothing, as in ``GROUPS ${groups}`` with ``groups`` unset, is the same as no ``GROUPS``.
The same holds for ``TOOLS`` and ``EXEC_OPTIONS``.
A ``<name>`` that is a keyword of the command is refused, so the 0.4 call ``ocx_project(NAME TOOLS BINS jq)`` becomes ``ocx_project(tools TOOLS jq)``.

The names of the 0.x releases of find_ocx are removed, and none passes silently.
Every command of the module refuses them with the replacement, and the build stops at the first one.

* A keyword of 0.4 in the arguments of :command:`ocx_project`, :command:`ocx_package` or :command:`ocx_policy`, such as ``NAME``, ``BINS``, ``PULL`` or ``SIGSTORE_TRUSTED_ROOT``.
  The exact upper-case word is refused before any argument is read, so it is never taken for a tool, a group or a package.
* A CMake variable of 0.4 that is defined, as a normal or a cache variable: ``OCX_FROZEN``, ``OCX_OFFLINE``, ``OCX_HOME``, ``OCX_INDEX`` and the others the migration page lists.
  The environment variable of the same name is not refused, because the environment of the build reaches ocx unchanged.
  ``cmake -U<name>`` clears an entry that a 0.4 configure left in the cache.
* The command ``ocx_index`` and the variables ``OCX_ALLOW_FLOATING``, ``OCX_REFRESH`` and ``OCX_PULL``.
* A read of ``OCX_<NAME>_RUN``, ``OCX_<NAME>_PATHS``, ``OCX_<NAME>_CONTENT``, ``OCX_<NAME>_ENV_KEYS`` or ``OCX_<NAME>_RUN_<BIN>``, with ``<NAME>`` and ``<BIN>`` upper-cased as 0.4 did.
  A call of :command:`ocx_project` or :command:`ocx_package` removes these cache entries from the build tree.
  It then watches the names: the ones it removed, and those of its ``TOOLS``.
  A later ``${...}`` or ``if(DEFINED ...)`` of one, in any directory, function or deferred call, is refused.
  The watch is silent for ``$CACHE{...}``, for a read before the call, and for ``OCX_<NAME>_ENV_<KEY>`` of a key that no cache entry named.

Tools and dependencies before ``project()``
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

The commands :command:`ocx_toolchain` and :command:`ocx_dependency_provider` serve a project whose ``CMakeLists.txt`` stays unedited.
The consumer writes a file of three lines and lists it in :variable:`CMAKE_PROJECT_TOP_LEVEL_INCLUDES`, in a preset or with ``-D``:

.. code-block:: cmake

  # cmake/ocx_preamble.cmake
  include(${CMAKE_CURRENT_LIST_DIR}/ocx.cmake)
  ocx_toolchain(GROUPS toolchain)
  ocx_dependency_provider(GROUPS deps)

.. code-block:: json

  { "version": 6, "configurePresets": [ { "name": "dev", "generator": "Ninja",
    "cacheVariables": {
      "CMAKE_PROJECT_TOP_LEVEL_INCLUDES": "${sourceDir}/cmake/ocx_preamble.cmake" } } ] }

The module never sets that variable: the choice of the file belongs to the user.
Both commands run in the file the first ``project()`` call includes, and refuse anywhere else.
The message says where to call them.
That covers ``CMakeLists.txt`` before or after ``project()``, a subdirectory, a second call, and ``cmake -P``.
ocx comes from discovery or ``OCX_BOOTSTRAP=ON``, because no ``ocx_bootstrap()`` has run at this point.

Both commands read the project file the way :command:`ocx_project` does and run ``ocx status`` first.
A stale or missing lock and an unknown group are refused before ``project()`` enables a language.
``FILE`` defaults to the ``ocx.toml`` of the top-level source directory, and a relative ``FILE`` is read from there.
``ocx.toml`` and ``ocx.lock`` are watched like those of :command:`ocx_project`.
The groups are required: the module chooses none for you.

.. command:: ocx_toolchain

  Puts the tools and prefixes of groups where an unedited ``find_program``, ``find_package(Python3)`` or a compiler named in the include file finds them.

  .. signature::
    ocx_toolchain([FILE <ocx.toml|dir>] GROUPS <group>... [LAZY_MODE <mode>])
    :target: ocx_toolchain
    :break: verbatim

  ``FILE``
    As for :command:`ocx_project`, but the default is the ``ocx.toml`` of the top-level source directory.

  ``GROUPS``
    The groups to use.
    The keyword is required.

  ``LAZY_MODE``
    As for :command:`ocx_project`.

  A second call in one configure is refused.
  Call it once, with every group in ``GROUPS``.

What ocx_toolchain sets
"""""""""""""""""""""""

The command runs one ``ocx env`` for the groups, which installs the packages unless the caller's lazy choice defers them.
The ``PATH`` rows are prepended to ``CMAKE_PROGRAM_PATH``, and the prefixes to ``CMAKE_PREFIX_PATH``.
A prefix is a ``CMAKE_PREFIX_PATH`` row as given.
For a ``PATH`` row it is the parent when the last segment is ``bin``, and the row itself otherwise, as for ``ROOT`` of :command:`ocx_package`.

Both variables are set in the scope the include file runs in, so the caller's own entries stay behind the module's.
Nothing is written to the cache.
The command sets nothing else: no ``ENV{PATH}``, no compiler variable and no generator.

Name the compiler
"""""""""""""""""

A compiler is named by the consumer.
The recipe that needs no ``--fresh`` names it in the include file, after the command:

.. code-block:: cmake

  ocx_toolchain(GROUPS toolchain)
  find_program(ocx_zig NAMES zig NO_CACHE REQUIRED)
  set(CMAKE_C_COMPILER "${ocx_zig}")
  set(CMAKE_C_COMPILER_ARG1 cc)

``find_program`` searches ``CMAKE_PROGRAM_PATH``, and the preset passes no compiler for CMake to compare with its cache.
Measured on CMake 3.25, 3.31 and 4.4: ``cmake --preset`` twice, then the build.

Limits of ocx_toolchain
"""""""""""""""""""""""

* The generator's build program is looked up before the include file runs, so ``ninja`` must be on ``PATH`` or be passed as ``CMAKE_MAKE_PROGRAM``.
* A tool that needs the composed environment of ocx at build time must be an entry point, or the build runs through ``<name>_EXEC`` of :command:`ocx_project`.
* CMake caches the path of the compiler, so a changed group needs a fresh build tree (``--fresh``).
* Naming the compiler with ``-DCMAKE_C_COMPILER=zig`` in a preset needs ``--fresh`` on every later ``cmake --preset``, even for an unchanged group.
  CMake rewrites the cached compiler to its resolved path.
  The preset passes the bare name again, and CMake then discards the cache before the include file has run, so the name is not found.
* Naming it in the preset's ``environment`` (``"CC": "zig cc"``) does not work either, because CMake looks ``CC`` up on the process ``PATH``, never on ``CMAKE_PROGRAM_PATH``.
  ``CC`` with the absolute link path ``${sourceDir}/.ocx/toolchain/links/<group>/<binding>/content/zig cc`` configures twice without ``--fresh``.
  It hard-codes the layout of the links, which is not an interface.
* Do not list ``CMAKE_PROJECT_TOP_LEVEL_INCLUDES`` in ``CMAKE_TRY_COMPILE_PLATFORM_VARIABLES``.
  The include file would run in every ``try_compile`` project, and the command refuses there.
* Under a lazy choice the ``PATH`` rows hold shims and a deferred package has no prefix yet.
  The command refuses and names the fix, ``LAZY_MODE never`` or the package's own setting.

.. command:: ocx_dependency_provider

  Serves ``find_package()`` from the bindings of groups.

  .. signature::
    ocx_dependency_provider([FILE <ocx.toml|dir>] GROUPS <group>... [LAZY_MODE <mode>])
    :target: ocx_dependency_provider
    :break: verbatim

  ``FILE``, ``GROUPS``, ``LAZY_MODE``
    As for :command:`ocx_toolchain`.

  It registers a provider with ``cmake_language(SET_DEPENDENCY_PROVIDER ... SUPPORTED_METHODS FIND_PACKAGE)``.
  ``ocx status`` gives the binding names of the groups, once, when the command runs.

How the provider serves a name
""""""""""""""""""""""""""""""

A ``find_package(<X> ...)`` whose ``<X>`` is exactly a binding name, with the case as written, runs one ``ocx env`` for the groups.
The call is shared with :command:`ocx_toolchain` when the file, the groups and the lazy mode are the same.
The rows of ``<X>`` are those whose ``package`` digest, the part after ``@``, is one of the ``platform_digests`` of the binding in the status report.
The module joins the two reports on that digest, computes no path and maps no platform.

``<X>_ROOT`` is set from the rows as for ``ROOT`` of :command:`ocx_package`.
It is a cache entry, and ``<X>_DIR`` is dropped from the cache when the value changes.
The binding wins over a ``-D<X>_ROOT`` of the caller, because the entry is written with ``FORCE``.
Leave the package out of ``GROUPS`` to choose the prefix yourself.

A project link keeps its path when the package behind a binding changes.
The module therefore resolves each prefix to the directory the link points to before it compares, and ``<X>_ROOT`` holds that directory.
The digests behind the binding are kept in the internal cache entry ``__OCX_ROOT_KEY_<X>``, the only entry besides ``<X>_ROOT``.
CMake before 4.4 does not resolve a Windows project link, so the digests tell a package change.

Then ``find_package(<X> <arguments> BYPASS_PROVIDER)`` runs with the arguments as they came.
A version, ``REQUIRED``, ``QUIET`` and ``COMPONENTS`` reach CMake.
Any other name, and any method but ``FIND_PACKAGE``, falls through to CMake untouched.
A binding whose rows are missing or deferred is refused with the fix.

A provider of your own
""""""""""""""""""""""

CMake allows one provider per configure, and a later registration replaces the earlier one.
A project with a provider of its own calls this command first and registers its own provider afterwards.
Its provider calls ``ocx_provide_dependency`` for the names it does not serve itself:

.. code-block:: cmake

  ocx_dependency_provider(GROUPS deps)
  macro(my_provider method name)
    if("${name}" STREQUAL "Special")
      # serve it here
    else()
      ocx_provide_dependency(my_served "${method}" "${name}")
      if(my_served)
        find_package("${name}" ${ARGN} BYPASS_PROVIDER)
      endif()
      unset(my_served)
    endif()
  endmacro()
  cmake_language(SET_DEPENDENCY_PROVIDER my_provider SUPPORTED_METHODS FIND_PACKAGE)

.. command:: ocx_provide_dependency

  Lets a dependency provider of your own serve the names that ocx serves.

  .. signature::
    ocx_provide_dependency(<served-var> <method> <name>)
    :target: ocx_provide_dependency
    :break: verbatim

  Sets ``<served-var>`` to true when ``<method>`` is ``FIND_PACKAGE`` and ``<name>`` is a binding of the groups of :command:`ocx_dependency_provider`.
  It sets ``<name>_ROOT`` then.
  The caller runs ``find_package(<name> ... BYPASS_PROVIDER)`` itself, in its own scope, because a function would lose the variables ``find_package`` sets.
  It refuses when :command:`ocx_dependency_provider` has not run.

Update the module files
^^^^^^^^^^^^^^^^^^^^^^^

.. command:: ocx_module_update

  Replaces ``ocx.cmake`` and the ``Findocx.cmake`` beside it with a released find_ocx version.

  .. signature::
    ocx_module_update()
    :target: ocx_module_update
    :break: verbatim

  The command runs in script mode only.
  ``cmake -P ocx.cmake`` calls it, and so does a call after ``include(ocx)`` from your own script.
  ``include(ocx)`` alone sends no request and writes nothing, and a configure that calls it stops with an error.

  .. code-block:: sh

    cmake -DOCX_MODULE_UPDATE_VERSION=v0.5.1 -P cmake/ocx.cmake

How the update runs
"""""""""""""""""""

1. It reads the release tag from :variable:`OCX_MODULE_UPDATE_VERSION`, else asks the GitHub releases API for the latest release.
2. It downloads the release ``SHA256SUMS`` and reads it strictly.
   It wants exactly one line each for ``ocx.cmake`` and ``Findocx.cmake``, in the format of ``sha256sum``.
   A line is the 64-digit lowercase hex sha256, two spaces or a space and ``*``, and the name.
   Any other line, name, case or length refuses the update, and nothing else in the file is trusted.
3. It downloads both files into ``.ocx-module-update-tmp`` beside ``ocx.cmake`` and checks each sha256 right after its download.
4. It refuses a release whose module version is lower than the running one, unless ``OCX_MODULE_UPDATE_VERSION`` names it.
5. It prints ``find_ocx: <old> -> <new> (<tag>)``, then moves both files into place.
   When the second move fails, the first file is put back.
   A failed update leaves the old pair as it was.

A directory without ``Findocx.cmake`` is updated for ``ocx.cmake`` alone.
The directory path of ``ocx.cmake`` must hold no semicolon, and the command writes only in that directory.
A refused update removes ``.ocx-module-update-tmp``.
An interrupted run can leave it, and so can a failed rollback, which keeps the old files there as ``old-<name>`` and says so.
The next run wipes it.

Trust in the update
"""""""""""""""""""

The ``SHA256SUMS`` file of the release is the trust root.
It comes from the same host as the two files, so the update rests on TLS to that host.
It catches a corrupt or partial download.
It never catches a host that serves a forged pair with a matching ``SHA256SUMS``.

Every URL is ``https`` and holds no ``@``.
A redirect to another ``https`` host is followed, and a hop to any scheme but ``https`` refuses the update.
A transient failure is retried like a download of ocx, and :variable:`OCX_INSTALL_CA_BUNDLE` applies.

.. variable:: OCX_MODULE_UPDATE_VERSION

  Release tag to install, ``vX.Y.Z``, where the ``v`` is optional.
  The default is the latest release on GitHub.
  Naming a tag is the only way to install a version lower than the running one.

.. variable:: OCX_MODULE_UPDATE_URL

  Base URL that serves ``<tag>/SHA256SUMS``, ``<tag>/ocx.cmake`` and ``<tag>/Findocx.cmake`` in place of the GitHub release downloads.
  It requires ``OCX_MODULE_UPDATE_VERSION``, because a mirror does not serve the releases API.
  ``https`` only, no ``@``, and the mirror must allow anonymous read.
#]=]

if(CMAKE_VERSION VERSION_LESS 3.25)
  message(
    FATAL_ERROR
    "find_ocx: ocx.cmake requires CMake >= 3.25; this is CMake ${CMAKE_VERSION}.  Fix: configure with CMake 3.25 or newer."
  )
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
      "${__OCX_MODULE_VERSION} from ${__ocx_this_file}.  "
      "Fix: vendor one copy and point CMAKE_MODULE_PATH at it."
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

# <out> = the environment variable <name>, empty when unset. An unset one is read
# only behind DEFINED, so --warn-uninitialized stays quiet.
function(__ocx_env out name)
  set(value "")
  if(DEFINED ENV{${name}})
    set(value "$ENV{${name}}")
  endif()
  set(${out} "${value}" PARENT_SCOPE)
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
    __ocx_env(home HOME)
    __ocx_env(xdg XDG_CACHE_HOME)
    if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
      __ocx_env(root LOCALAPPDATA)
    elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Darwin" AND NOT home STREQUAL "")
      set(root "${home}/Library/Caches")
    elseif(NOT xdg STREQUAL "" AND IS_ABSOLUTE "${xdg}")
      set(root "${xdg}")
    elseif(NOT home STREQUAL "")
      set(root "${home}/.cache")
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
  set(core "")
  set(full "")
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

# Sets a staged binary to mode 755, so that it runs whatever mode its source had. Windows has no mode.
function(__ocx_make_executable file)
  if(NOT CMAKE_HOST_WIN32)
    file(
      CHMOD "${file}"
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
  set(force FALSE)
  if(ARGC GREATER 5)
    set(force "${ARGV5}")
  endif()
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
  elseif(url MATCHES "^[A-Za-z][A-Za-z0-9+.-]*://")
    string(REGEX REPLACE "[?#].*$" "" shown "${url}")
    set(${out} "${shown}" PARENT_SCOPE)
  else()
    set(${out} "(not an URL)" PARENT_SCOPE)
  endif()
endfunction()

# Refuses a URL that is not https, has no host, carries userinfo or holds a
# character outside the plain URL set. Never echoes the URL, only its display form.
function(__ocx_url_check url what)
  __ocx_url_display(shown "${url}")
  if(NOT url MATCHES "^https://")
    set(fix "use an https:// URL; plain http is never used")
    if(url MATCHES "^file:" AND what MATCHES "^OCX_INSTALL_")
      set(
        fix
        "a file:// URL was removed: for a local ocx set OCX_INSTALL_BINARY to its absolute path and OCX_INSTALL_BINARY_SHA256 to its sha256, or serve the files over https"
      )
    endif()
    __ocx_refuse("${what} ${shown} is not an https URL" "${fix}")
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
      "remove the user and password; a mirror must allow anonymous read"
    )
  endif()
  if(NOT url MATCHES "^https://[^/?#]")
    __ocx_refuse("${what} has no host" "give a URL such as https://host/path")
  endif()
endfunction()

# <out> = the file of OCX_INSTALL_CA_BUNDLE, unset when the knob is. A ';' would
# add file(DOWNLOAD) options, a later TLS_VERIFY OFF among them.
function(__ocx_ca_bundle out)
  __ocx_knob(ca OCX_INSTALL_CA_BUNDLE)
  if(DEFINED ca)
    if(ca MATCHES ";" OR NOT EXISTS "${ca}" OR IS_DIRECTORY "${ca}")
      __ocx_refuse(
        "OCX_INSTALL_CA_BUNDLE=${ca} is not a file"
        "point it at a PEM file of CA certificates"
      )
    endif()
    set(${out} "${ca}" PARENT_SCOPE)
  else()
    unset(${out} PARENT_SCOPE)
  endif()
endfunction()

# Removes <clean> (a caller's staging directory, may be empty) and refuses: a
# refused download must not leave the caller's files behind.
function(__ocx_fetch_refuse clean what fix)
  if(NOT "${clean}" STREQUAL "")
    file(REMOVE_RECURSE "${clean}")
  endif()
  __ocx_refuse("${what}" "${fix}")
endfunction()

# Downloads <url> to <dest> over verified TLS, up to three attempts. Retries
# curl 7 (refused), 28 (timeout) and HTTP 408, 429, 5xx after 1 s, then 2 s.
# STATUS holds curl's code only; the HTTP code is read from LOG, whose text
# also holds query tokens and Authorization headers: LOG is never printed or
# stored, and is unset before this function returns. A hop to any scheme but
# https (LOG: "Issue another request to this URL: 'ftp:") refuses the transfer.
# A failed attempt leaves no file. CLEAN <dir> is removed before any refusal.
#
# The hash is checked here with file(SHA256), not with EXPECTED_HASH (measured
# on CMake 3.25, 3.31 and 4.4): EXPECTED_HASH raises a non-fatal CMake error
# that marks the whole configure failed, also after an HTTP error that a
# retry then cures. Checking it ourselves keeps a retried transfer clean and
# gives a refusal that names the cause.
function(__ocx_fetch url dest what)
  cmake_parse_arguments(PARSE_ARGV 3 arg "" "SHA256;CLEAN" "")
  __ocx_url_display(shown "${url}")
  # __OCX_DOWNLOAD_TIMEOUT is a test seam, not a documented knob. Digits only:
  # a ';' would add file(DOWNLOAD) options, a later TLS_VERIFY OFF among them.
  __ocx_knob(seconds __OCX_DOWNLOAD_TIMEOUT)
  if(NOT DEFINED seconds)
    set(seconds 120)
  elseif(NOT seconds MATCHES "^[0-9]+$")
    __ocx_fetch_refuse(
      "${arg_CLEAN}"
      "__OCX_DOWNLOAD_TIMEOUT '${seconds}' is not a number of seconds"
      "unset it"
    )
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
  __ocx_ca_bundle(ca)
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
    # A hop to any scheme but https is refused whatever its outcome: the request has gone out.
    string(
      REGEX MATCHALL "Issue another request to this URL: '[A-Za-z][A-Za-z0-9+.-]*:"
      hops
      "${log}"
    )
    foreach(hop IN LISTS hops)
      string(TOLOWER "${hop}" hop)
      if(NOT hop MATCHES ": 'https:$")
        unset(log)
        file(REMOVE "${dest}")
        string(REGEX REPLACE "^.*'(.*):$" "\\1" scheme "${hop}")
        if(scheme STREQUAL "http")
          set(scheme "plain http")
        endif()
        __ocx_fetch_refuse(
          "${arg_CLEAN}"
          "the download of ${what} ${shown} was redirected to ${scheme}"
          "fix the server or mirror so that it redirects to https only"
        )
      endif()
    endforeach()
    if(code EQUAL 0)
      unset(log)
      if(DEFINED arg_SHA256)
        file(SHA256 "${dest}" actual)
        if(NOT actual STREQUAL arg_SHA256)
          file(REMOVE "${dest}")
          __ocx_fetch_refuse(
            "${arg_CLEAN}"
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
  __ocx_fetch_refuse(
    "${arg_CLEAN}"
    "could not download ${what} ${shown} (${why}, ${tries} attempt(s))"
    "${fix}"
  )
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

# <out> = the sha256 that the embedded snapshot lists for <version> and <target>
# (build metadata after '+' ignored) when it differs from <sha256>, else empty.
# Keeps a custom manifest from putting its own bytes under a release that the
# snapshot knows: the cache entry is keyed by the version the binary reports.
function(__ocx_snapshot_differs out version target sha256)
  set(${out} "" PARENT_SCOPE)
  string(REGEX REPLACE "\\+.*$" "" plain "${version}")
  get_property(snapshot GLOBAL PROPERTY __OCX_DIST_JSON)
  __ocx_find_row(known "${snapshot}" "${plain}" "${target}")
  if(known STREQUAL "")
    return()
  endif()
  __ocx_field(known_sha "${known}" sha256)
  if(NOT known_sha STREQUAL sha256)
    set(${out} "${known_sha}" PARENT_SCOPE)
  endif()
endfunction()

# Contract for the download step. Inputs:
#   TARGET      release target triple (host's, or the TRIPLE argument)
#   CACHE_ROOT  <cache>/find_ocx/v1, never empty here
#   VERSION     requirement: empty, X.Y.Z, latest or latest_next (already validated)
#   FORCE       replace a cache entry instead of reusing it
# Result: <out> = absolute path of the installed binary. The caller publishes it.
function(__ocx_ensure out)
  cmake_parse_arguments(PARSE_ARGV 1 arg "FORCE" "TARGET;CACHE_ROOT;VERSION" "")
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
    __ocx_snapshot_differs(known_sha "${version}" "${target}" "${row_sha}")
    if(NOT known_sha STREQUAL "")
      __ocx_refuse(
        "the manifest ${manifest_shown} lists ocx ${version} for ${target} with sha256 ${row_sha}, the embedded snapshot with ${known_sha}"
        "use a manifest that carries the published sha256 of every release the snapshot knows"
      )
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
  __ocx_make_executable("${staging}/${exe}")

  # 7. The staged binary must run and be the release the manifest named.
  set_property(GLOBAL PROPERTY __OCX_REQUIRE "${core}")
  __ocx_check(reason bin_core full "${staging}/${exe}")
  if(NOT reason STREQUAL "")
    __ocx_refuse(
      "the ocx downloaded from ${archive_shown} was rejected: ${reason}"
      "check that the manifest row for ocx ${version} points at that release; nothing was installed"
    )
  endif()
  if(custom)
    # The entry is keyed by the version the binary reports, which may differ from the row's.
    __ocx_snapshot_differs(known_sha "${full}" "${target}" "${row_sha}")
    if(NOT known_sha STREQUAL "")
      file(REMOVE_RECURSE "${staging}")
      __ocx_refuse(
        "the ocx downloaded from ${archive_shown} reports version ${full}, which the embedded snapshot lists with sha256 ${known_sha}, not the manifest's ${row_sha}"
        "use a manifest that carries the published sha256 of every release the snapshot knows; nothing was installed"
      )
    endif()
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
      set(fix "set OCX_BOOTSTRAP to ON or OFF, or unset it")
      string(TOUPPER "${bootstrap}" upper)
      if(upper STREQUAL "ALWAYS")
        set(
          fix
          "ALWAYS was removed: call ocx_bootstrap(FORCE) or set OCX_INSTALL_FORCE=1 to skip the pin, PATH and the cache, or set OCX_BOOTSTRAP to ON or OFF"
        )
      endif()
      __ocx_refuse("OCX_BOOTSTRAP is '${bootstrap}', which is neither ON nor OFF" "${fix}")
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
  string(TOLOWER "${force}" force)
  if(arg_FORCE OR force MATCHES "^(1|true|yes)$")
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
  __ocx_ca_bundle(ca)
  if(DEFINED ca)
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
    __ocx_make_executable("${staging}/${exe}")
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
    __ocx_env(pin OCX_BINARY_PIN)
    if(NOT pin STREQUAL "")
      __ocx_check(reason core full "${pin}")
      if(NOT reason STREQUAL "")
        __ocx_refuse(
          "OCX_BINARY_PIN=${pin} was rejected: ${reason}. The pin is inherited from an outer ocx"
          "pass -DOCX_EXECUTABLE=<ocx>, which outranks the pin, or run unset OCX_BINARY_PIN"
        )
      endif()
      __ocx_publish("${pin}" pin "${core}" "${full}")
      return()
    endif()

    # 4. PATH
    __ocx_env(path_env PATH)
    file(TO_CMAKE_PATH "${path_env}" path_entries)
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
      # Only a '-' part before any '+' makes a prerelease; build metadata after '+' never lowers the rank.
      set(keyed "")
      foreach(entry IN LISTS entries)
        string(REGEX REPLACE "[-+].*$" "" entry_core "${entry}")
        string(REGEX REPLACE "[+].*$" "" entry_nometa "${entry}")
        if(entry_nometa STREQUAL entry_core)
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
    get_property(include_route GLOBAL PROPERTY __OCX_INCLUDE_ROUTE)
    if(include_route)
      set(
        fix
        "pass -DOCX_BOOTSTRAP=ON, or set OCX_EXECUTABLE, or call ocx_bootstrap() in the include file before ocx_toolchain or ocx_dependency_provider"
      )
    endif()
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
  # Whole arguments: CMake below 3.31 leaves arg_<keyword> unset for an empty value, and a ';'
  # would split on its way to the resolver.
  set(i 0)
  while(i LESS ARGC)
    if("${ARGV${i}}" STREQUAL "VERSION" OR "${ARGV${i}}" STREQUAL "TRIPLE")
      set(keyword "${ARGV${i}}")
      math(EXPR i "${i} + 1")
      if(i LESS ARGC)
        if("${ARGV${i}}" STREQUAL "")
          __ocx_refuse(
            "ocx_bootstrap: ${keyword} is empty"
            "set the variable that holds it before the call, or drop ${keyword}"
          )
        elseif("${ARGV${i}}" MATCHES ";")
          __ocx_refuse(
            "ocx_bootstrap: ${keyword} contains a semicolon: ${ARGV${i}}"
            "give ${keyword} one value without ';'"
          )
        endif()
      endif()
    endif()
    math(EXPR i "${i} + 1")
  endwhile()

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

# Configure-time ocx calls are small and mostly offline. The two timeouts are
# in seconds; the long one covers an install on a slow link.
set(__OCX_T_STATUS_TIMEOUT 120)
set(__OCX_T_INSTALL_TIMEOUT 1800)
set_property(GLOBAL PROPERTY __OCX_T_STATUS_TIMEOUT "${__OCX_T_STATUS_TIMEOUT}")
set_property(GLOBAL PROPERTY __OCX_T_INSTALL_TIMEOUT "${__OCX_T_INSTALL_TIMEOUT}")

# include_guard(GLOBAL) runs this file in the scope of the first include only, so
# the __OCX_T_* constants are plain variables of that scope. Each is copied to a GLOBAL
# property where it is set, and each reader calls this macro first to see it in its own
# scope. A variable the caller already set wins (the test seam of the two timeouts).
macro(__ocx_t_constants)
  foreach(
    __ocx_c
    IN
    ITEMS STATUS_TIMEOUT INSTALL_TIMEOUT GONE_KEYWORDS GONE_VARIABLES DEFER_HINT
  )
    if(NOT DEFINED __OCX_T_${__ocx_c})
      get_property(__OCX_T_${__ocx_c} GLOBAL PROPERTY __OCX_T_${__ocx_c})
    endif()
  endforeach()
  unset(__ocx_c)
endmacro()

# --- Removed names ----------------------------------------------------------

# Keywords of the 0.4 commands that 0.5 dropped: "<commands>|<KEYWORD>|<fix>". A semicolon in a
# row would split it, so none has one.
set(
  __OCX_T_SIGSTORE
  "use the trusted_root key of a sigstore.<fulcio host> table in a config.toml tier, which --config <file> in OCX_ARGS or OCX_CONFIG adds, because ocx reads the root for an install from there"
)
set(
  __OCX_T_GONE_KEYWORDS
  "ocx_project,ocx_package|NAME|put the name first, as in ocx_project(<name> ...) and ocx_package(<name> PACKAGES <id>...)"
  "ocx_project|TOML|use FILE <ocx.toml or its directory>"
  "ocx_project|LOCK|drop it, the lock is the ocx.lock beside the project file"
  "ocx_project|PLATFORM|use ocx_package(<name> PACKAGES <id>... ROOT PLATFORM <platform>), ocx_project has no platform"
  "ocx_package|PACKAGE|use PACKAGES <id>..."
  "ocx_project,ocx_package|BINS|drop it when you only run tools through the prefix, and with TARGETS use TOOLS <tool>... to pick executables"
  "ocx_project,ocx_package|PULL|use TARGETS or, for a prefix, ROOT to install at configure, otherwise ocx installs when the build first runs the tool"
  "ocx_package|NO_ROOT|drop it, ROOT is opt-in now"
  "ocx_package|INDEX|use --index <dir> in OCX_ARGS"
  "ocx_package|NO_INDEX|drop it, or use --remote in OCX_ARGS for live lookups"
  "ocx_project,ocx_package|CONFIG|use --config <file> in OCX_ARGS, or the environment variable OCX_CONFIG"
  "ocx_project,ocx_package|NO_CONFIG|use the environment variable OCX_NO_CONFIG"
  "ocx_project,ocx_package|PATCH_SNAPSHOT|use the environment variable OCX_PATCH_SNAPSHOT"
  "ocx_policy|SIGSTORE_TRUSTED_ROOT|${__OCX_T_SIGSTORE}"
)
set_property(GLOBAL PROPERTY __OCX_T_GONE_KEYWORDS "${__OCX_T_GONE_KEYWORDS}")

# CMake variables of the 0.4 module that 0.5 does not read: "<NAME>|<fix>". The environment of
# the build reaches ocx unchanged, so most are the environment variable of the same name.
set(
  __OCX_T_GONE_VARIABLES
  "OCX_INDEX|use --index <dir> in OCX_ARGS, or the environment variable OCX_INDEX"
  "OCX_FROZEN|use --frozen in OCX_ARGS, or the environment variable OCX_FROZEN"
  "OCX_OFFLINE|use --offline in OCX_ARGS, or the environment variable OCX_OFFLINE"
  "OCX_REMOTE|use --remote in OCX_ARGS, or the environment variable OCX_REMOTE"
  "OCX_JOBS|use --jobs <n> in OCX_ARGS, or the environment variable OCX_JOBS"
  "OCX_CONFIG|use --config <file> in OCX_ARGS, or the environment variable OCX_CONFIG"
  "OCX_HOME|use the environment variable OCX_HOME"
  "OCX_NO_CONFIG|use the environment variable OCX_NO_CONFIG"
  "OCX_MIRRORS|use the environment variable OCX_MIRRORS"
  "OCX_INSECURE_REGISTRIES|use the environment variable OCX_INSECURE_REGISTRIES"
  "OCX_DEFAULT_REGISTRY|use the environment variable OCX_DEFAULT_REGISTRY"
  "OCX_MANAGED_CONFIG|use the environment variable OCX_MANAGED_CONFIG"
  "OCX_PATCHES|use the environment variable OCX_PATCHES"
  "OCX_PATCH_SNAPSHOT|use the environment variable OCX_PATCH_SNAPSHOT"
  "OCX_PROJECT_FILE|use FILE <ocx.toml or its directory> of ocx_project"
  "OCX_DEFAULT_PLATFORM|use PLATFORM <platform> of ocx_package, with ROOT"
  "OCX_SIGSTORE_TRUSTED_ROOT|${__OCX_T_SIGSTORE}"
  "OCX_SELF_UPDATE_VERSION|use OCX_MODULE_UPDATE_VERSION"
  "OCX_SELF_UPDATE_URL|use OCX_MODULE_UPDATE_URL"
)
set_property(GLOBAL PROPERTY __OCX_T_GONE_VARIABLES "${__OCX_T_GONE_VARIABLES}")

# Refuses a CMake variable of the 0.4 module that 0.5 does not read. The module update calls it too.
function(__ocx_t_removed_variables)
  __ocx_t_constants()
  foreach(row IN LISTS __OCX_T_GONE_VARIABLES)
    string(REPLACE "|" ";" row "${row}")
    list(GET row 0 name)
    list(GET row 1 fix)
    if(DEFINED ${name})
      __ocx_refuse(
        "the CMake variable ${name} is no longer read"
        "${fix}, and remove -D${name} (cmake -U${name} clears an entry that a 0.x configure left in the cache)"
      )
    endif()
  endforeach()
endfunction()

# Refuses every name of the 0.4 module that 0.5 dropped, with its replacement. <argv> is the
# caller's "${ARGV}": a keyword is refused before any parsing takes it for a tool or a package.
function(__ocx_t_removed command argv)
  __ocx_t_constants()
  foreach(row IN LISTS __OCX_T_GONE_KEYWORDS)
    string(REPLACE "|" ";" row "${row}")
    list(GET row 0 commands)
    list(GET row 1 keyword)
    list(GET row 2 fix)
    string(REPLACE "," ";" commands "${commands}")
    if(command IN_LIST commands AND keyword IN_LIST argv)
      __ocx_refuse("${command}: ${keyword} was removed in find_ocx 0.5" "${fix}")
    endif()
  endforeach()
  __ocx_t_removed_variables()
  if(DEFINED OCX_ALLOW_FLOATING OR DEFINED ENV{OCX_ALLOW_FLOATING})
    __ocx_refuse(
      "OCX_ALLOW_FLOATING was removed: the module no longer polices floating tags"
      "pin tags with the ocx.lock of ocx_project(), pin an ocx_package identifier by its @sha256 digest, or pass --index <dir> and --frozen through OCX_ARGS, and remove OCX_ALLOW_FLOATING"
    )
  endif()
  if(DEFINED OCX_REFRESH OR DEFINED ENV{OCX_REFRESH})
    __ocx_refuse(
      "OCX_REFRESH was removed: the module keeps no resolution memo across configures"
      "run 'ocx --project <dir> lock' to refresh a lock, or add --remote to OCX_ARGS, and remove OCX_REFRESH"
    )
  endif()
  if(DEFINED OCX_PULL OR DEFINED ENV{OCX_PULL})
    __ocx_refuse(
      "OCX_PULL was removed: configure moves no package bytes"
      "add TARGETS to the call to install at configure, or run 'ocx pull' before the build, and remove OCX_PULL"
    )
  endif()
endfunction()

# A read of a result of the 0.4 module fails, with the form that replaces it.
function(__ocx_t_gone_read var access)
  if(access MATCHES "^UNKNOWN_(READ|DEFINED)_ACCESS$")
    get_property(name GLOBAL PROPERTY "__OCX_T_GONE:${var}")
    __ocx_refuse(
      "${var} was removed in find_ocx 0.5"
      "use \${${name}_EXEC} as the command prefix, as in \${${name}_EXEC} <tool>, or ocx_get_exec(<out> ${name}) in another directory; TARGETS gives <name>::<tool> and ROOT gives a prefix"
    )
  endif()
endfunction()

# A 0.4 build tree still caches OCX_<NAME>_RUN and its kin, whose old command lines would run.
# Drops them, and watches each name, built as 0.4 built it, so that a read fails. <tools> is a list.
function(__ocx_t_retire name tools)
  string(TOUPPER "${name}" id)
  string(MAKE_C_IDENTIFIER "${id}" id)
  set(gone OCX_${id}_RUN OCX_${id}_PATHS OCX_${id}_CONTENT OCX_${id}_ENV_KEYS)
  foreach(tool IN LISTS tools)
    string(TOUPPER "${tool}" tool_id)
    string(MAKE_C_IDENTIFIER "${tool_id}" tool_id)
    list(APPEND gone OCX_${id}_RUN_${tool_id})
  endforeach()
  get_cmake_property(cached CACHE_VARIABLES)
  foreach(var IN LISTS cached)
    if(var MATCHES "^OCX_${id}_(RUN(_.+)?|PATHS|CONTENT|ENV_.+)$")
      list(APPEND gone ${var})
      unset(${var} CACHE)
    endif()
  endforeach()
  list(REMOVE_DUPLICATES gone)
  foreach(var IN LISTS gone)
    get_property(watched GLOBAL PROPERTY "__OCX_T_GONE:${var}" SET)
    if(NOT watched)
      variable_watch(${var} __ocx_t_gone_read)
    endif()
    set_property(GLOBAL PROPERTY "__OCX_T_GONE:${var}" "${name}")
  endforeach()
endfunction()

function(ocx_index)
  __ocx_refuse(
    "ocx_index was removed in find_ocx 0.5"
    "freeze resolution with the ocx.lock of ocx_project(), or pass --index <dir> and --frozen through OCX_ARGS; refresh a committed index with: ocx index update --index <dir> <package>..."
  )
endfunction()

# --- Environment and prefix -------------------------------------------------

# <value> enters a command that CMake evaluates later: a '$<' would be a
# generator expression there, so the build would run other arguments than the
# configure checked.
function(__ocx_t_nogenex what value)
  if("${value}" MATCHES "\\$<")
    __ocx_refuse(
      "${what} contains a generator expression: ${value}"
      "use a value without '$<', CMake would evaluate it in the build command"
    )
  endif()
endfunction()

# A prefix is a CMake list, so a value with a semicolon cannot be one element.
function(__ocx_t_nosemi what value)
  if("${value}" MATCHES ";")
    __ocx_refuse(
      "${what} contains a semicolon: ${value}"
      "use a value without ';', the command prefix is a CMake list"
    )
  endif()
  __ocx_t_nogenex("${what}" "${value}")
endfunction()

# One argument of a command: the prefix is a list, so none may be empty or hold a semicolon.
function(__ocx_t_arg command i value before)
  if("${value}" STREQUAL "")
    if(i EQUAL 0)
      set(where "the name")
    else()
      set(where "the argument after ${before}")
    endif()
    __ocx_refuse(
      "${command}: ${where} is empty"
      "set the variable that holds it before the call, or drop that argument"
    )
  endif()
  __ocx_t_nosemi("${command}: argument ${i}" "${value}")
endfunction()

# <out> = the `cmake -E env` entries every ocx process of a command gets.
# <with_project> is true for a command that passes --project: only then is
# OCX_NO_PROJECT=1 set, as the plan says.
function(__ocx_t_env out with_project)
  __ocx_binary(ocx)
  __ocx_t_nosemi("the ocx path" "${ocx}")
  set(entries "OCX_BINARY_PIN=${ocx}")
  if(with_project)
    list(APPEND entries "OCX_NO_PROJECT=1")
  endif()
  # A CMake variable of the same name replaces a default; empty drops it. A
  # variable the environment already sets is the caller's choice: it passes through.
  foreach(
    default
    IN
    ITEMS OCX_NO_CONSENT=1 OCX_NO_UPDATE_CHECK=1 OCX_SELF_UPDATE=manual OCX_NO_CONFIG_REFRESH=1
  )
    string(REGEX MATCH "^([A-Z_]+)=(.*)$" unused "${default}")
    set(name "${CMAKE_MATCH_1}")
    set(value "${CMAKE_MATCH_2}")
    if(DEFINED ${name})
      set(value "${${name}}")
    elseif(DEFINED ENV{${name}})
      continue()
    endif()
    if(value STREQUAL "")
      continue()
    endif()
    __ocx_t_nosemi("${name}" "${value}")
    list(APPEND entries "${name}=${value}")
  endforeach()
  get_property(ca GLOBAL PROPERTY __OCX_EXTRA_CA_CERTS)
  # A defined OCX_EXTRA_CA_CERTS variable replaces the recorded bundle; empty forwards none.
  if(DEFINED OCX_EXTRA_CA_CERTS)
    set(ca "${OCX_EXTRA_CA_CERTS}")
  endif()
  if(NOT "${ca}" STREQUAL "")
    __ocx_t_nosemi("the CA bundle" "${ca}")
    list(APPEND entries "OCX_EXTRA_CA_CERTS=${ca}")
  endif()
  get_property(unverified GLOBAL PROPERTY __OCX_POLICY_UNVERIFIED)
  get_property(yanked GLOBAL PROPERTY __OCX_POLICY_YANKED)
  if(unverified)
    list(APPEND entries "OCX_NO_VERIFY=1")
  else()
    list(APPEND entries "--unset=OCX_NO_VERIFY")
  endif()
  if(yanked)
    list(APPEND entries "OCX_ALLOW_YANKED=1")
  else()
    list(APPEND entries "--unset=OCX_ALLOW_YANKED")
  endif()
  set(${out} "${entries}" PARENT_SCOPE)
endfunction()

function(ocx_policy)
  __ocx_t_removed(ocx_policy "${ARGV}")
  cmake_parse_arguments(PARSE_ARGV 0 arg "ALLOW_UNVERIFIED;ALLOW_YANKED" "" "")
  if(NOT "${arg_UNPARSED_ARGUMENTS}" STREQUAL "")
    __ocx_refuse(
      "ocx_policy: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}"
      "use ocx_policy([ALLOW_UNVERIFIED] [ALLOW_YANKED])"
    )
  endif()
  set_property(GLOBAL PROPERTY __OCX_POLICY_UNVERIFIED "${arg_ALLOW_UNVERIFIED}")
  set_property(GLOBAL PROPERTY __OCX_POLICY_YANKED "${arg_ALLOW_YANKED}")
endfunction()

# <head_out> = the head of a result prefix, up to and including the ocx path and
# the root flags; <entries_out> = the env entries, for the configure-time calls.
function(__ocx_t_head head_out entries_out with_project)
  __ocx_t_env(entries ${with_project})
  __ocx_binary(ocx)
  __ocx_knob(root_args OCX_ARGS)
  __ocx_t_nogenex("OCX_ARGS" "${root_args}")
  __ocx_t_nosemi("CMAKE_COMMAND" "${CMAKE_COMMAND}")
  set(
    ${head_out}
    "${CMAKE_COMMAND}"
    -E
    env
    ${entries}
    --
    "${ocx}"
    ${root_args}
    PARENT_SCOPE
  )
  set(${entries_out} "${entries}" PARENT_SCOPE)
endfunction()

function(ocx_get_exec out name)
  get_property(known GLOBAL PROPERTY "OCX_EXEC_${name}" SET)
  if(NOT known)
    __ocx_refuse(
      "no command prefix named '${name}'"
      "call ocx_project(${name} ...) or ocx_package(${name} ...) first"
    )
  endif()
  get_property(exec_prefix GLOBAL PROPERTY "OCX_EXEC_${name}")
  set(${out} "${exec_prefix}" PARENT_SCOPE)
endfunction()

# --- The one configure-time call --------------------------------------------

# Runs `ocx <OCX_ARGS> --format json <args>` under `cmake -E env <entries> OCX_QUIET=0`
# and stores stdout in <out>. <entries_var> and <args_var> name caller variables that
# hold the lists, so no value is mistaken for a keyword. A failure is a refusal that
# prints the exit code, the detail slug and the message, branches on code and slug
# only, and never retries. <dir> is the project directory the lock fix names.
function(
  __ocx_t_call
  out
  word
  timeout
  dir
  entries_var
  args_var
)
  __ocx_binary(ocx)
  __ocx_knob(root_args OCX_ARGS)
  execute_process(
    COMMAND
      "${CMAKE_COMMAND}" -E env ${${entries_var}} OCX_QUIET=0 -- "${ocx}" ${root_args} --format json
      ${${args_var}}
    RESULT_VARIABLE rc
    OUTPUT_VARIABLE stdout
    ERROR_VARIABLE stderr
    ENCODING UTF-8
    TIMEOUT ${timeout}
  )
  string(STRIP "${stderr}" stderr)
  # A timeout sets rc to text, not a number.
  if(NOT rc MATCHES "^[0-9]+$")
    __ocx_refuse(
      "ocx ${word} did not finish: ${rc} (limit ${timeout} s)"
      "run the configure again, or run the same ocx command by hand to see where it stops"
    )
  endif()
  if(NOT rc EQUAL 0)
    string(JSON detail ERROR_VARIABLE err GET "${stdout}" error detail)
    if(err)
      set(detail "")
    endif()
    string(JSON message ERROR_VARIABLE err GET "${stdout}" error message)
    if(err OR "${message}" STREQUAL "")
      set(message "${stderr}")
    endif()
    string(STRIP "${message}" message)
    if("${message}" STREQUAL "")
      set(message "no message")
    endif()
    set(tag "")
    if(rc EQUAL 75)
      set(tag " (transient, run again)")
    elseif(NOT "${detail}" STREQUAL "")
      set(tag " (${detail})")
    endif()
    if(detail STREQUAL "lock_missing" OR detail STREQUAL "lock_stale")
      set(fix "run: ocx --project ${dir} lock")
    elseif(rc EQUAL 75)
      set(fix "run the configure again, ocx says the failure is transient")
    elseif(rc EQUAL 79 AND detail STREQUAL "package_not_found")
      set(
        fix
        "check the package identifier, and when OCX_ARGS holds --offline, run ocx pull while online or drop --offline"
      )
    elseif(rc EQUAL 74 AND detail MATCHES "^extra_ca_")
      # ocx caps the bundle it reads at a size of its own; the module does not know the number.
      set(
        fix
        "ocx cannot read the CA bundle in OCX_EXTRA_CA_CERTS, the file may be over its size cap; pass -DOCX_EXTRA_CA_CERTS= (defined and empty) so that the module forwards no bundle from OCX_INSTALL_CA_BUNDLE, or point it at a smaller bundle"
      )
    else()
      set(fix "fix the cause ocx names above, then configure again")
    endif()
    __ocx_refuse("ocx ${word} exited ${rc}${tag}: ${message}" "${fix}")
  endif()
  if(NOT "${stderr}" STREQUAL "")
    message(VERBOSE "find_ocx: ocx ${word}: ${stderr}")
  endif()
  set(${out} "${stdout}" PARENT_SCOPE)
endfunction()

# --- Project: file, status, checks ------------------------------------------

# <file_out> and <dir_out>: the absolute project file and its directory.
function(__ocx_t_project_file file_out dir_out given)
  if("${given}" STREQUAL "")
    set(given "${CMAKE_CURRENT_SOURCE_DIR}")
  endif()
  get_filename_component(path "${given}" ABSOLUTE BASE_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
  if(IS_DIRECTORY "${path}")
    set(path "${path}/ocx.toml")
  endif()
  __ocx_t_nosemi("the project file" "${path}")
  if(NOT EXISTS "${path}")
    __ocx_refuse(
      "there is no project file at ${path}"
      "create it, or pass FILE <ocx.toml or its directory>"
    )
  endif()
  get_filename_component(dir "${path}" DIRECTORY)
  set(${file_out} "${path}" PARENT_SCOPE)
  set(${dir_out} "${dir}" PARENT_SCOPE)
endfunction()

# <out> = the `ocx status` report of <file>; one call per file per configure.
function(__ocx_t_status out file dir entries_var)
  __ocx_t_constants()
  get_property(memo GLOBAL PROPERTY "__OCX_STATUS:${file}")
  if("${memo}" STREQUAL "")
    set(args --project "${file}" status)
    __ocx_t_call(memo status ${__OCX_T_STATUS_TIMEOUT} "${dir}" ${entries_var} args)
    # A flag such as --quiet empties stdout; a report that is not one must not pass as current.
    string(JSON current ERROR_VARIABLE err GET "${memo}" lock current)
    if(err)
      __ocx_refuse(
        "ocx printed no status report"
        "run the same ocx command by hand and check its output, and drop any root flag in OCX_ARGS that silences it, such as --quiet"
      )
    endif()
    set_property(GLOBAL PROPERTY "__OCX_STATUS:${file}" "${memo}")
  endif()
  set(${out} "${memo}" PARENT_SCOPE)
endfunction()

# Names of the members of the JSON object at <path...>, as a list.
function(__ocx_t_members out json)
  set(names "")
  string(JSON count ERROR_VARIABLE err LENGTH "${json}" ${ARGN})
  if(NOT err AND count GREATER 0)
    math(EXPR last "${count} - 1")
    foreach(i RANGE ${last})
      string(JSON member MEMBER "${json}" ${ARGN} ${i})
      list(APPEND names "${member}")
    endforeach()
  endif()
  set(${out} "${names}" PARENT_SCOPE)
endfunction()

# Refuses a lock that is not current, a group the report does not list and,
# when <check_tools> is true, a tool that is no binding of the selected groups.
# <groups_var> and <tools_var> name variables of the caller.
function(
  __ocx_t_check_project
  report
  file
  dir
  check_tools
  groups_var
  tools_var
)
  set(groups ${${groups_var}})
  set(tools ${${tools_var}})
  string(JSON current ERROR_VARIABLE err GET "${report}" lock current)
  # Only a current lock passes: a state that a later ocx adds is not taken for one.
  if(NOT err AND NOT current STREQUAL "current")
    if(current STREQUAL "stale")
      set(what "the lock beside ${file} is stale: ocx.toml changed after it was locked")
    else()
      set(what "${file} has no usable ocx.lock")
    endif()
    __ocx_refuse("${what}" "run: ocx --project ${dir} lock")
  endif()
  __ocx_t_members(known "${report}" groups)
  foreach(group IN LISTS groups)
    if(NOT "${group}" IN_LIST known)
      string(REPLACE ";" ", " listed "${known}")
      __ocx_refuse(
        "group '${group}' is not in ${file}; the known groups are: ${listed}"
        "name one of the known groups in GROUPS, or add the group to ocx.toml"
      )
    endif()
  endforeach()
  if(check_tools AND NOT "${tools}" STREQUAL "")
    set(selected ${groups})
    if("${selected}" STREQUAL "")
      set(selected default)
    endif()
    set(bindings "")
    foreach(group IN LISTS selected)
      __ocx_t_members(members "${report}" groups "${group}" tools)
      list(APPEND bindings ${members})
    endforeach()
    foreach(tool IN LISTS tools)
      if(NOT "${tool}" IN_LIST bindings)
        string(REPLACE ";" ", " listed "${bindings}")
        string(REPLACE ";" ", " chosen "${selected}")
        __ocx_refuse(
          "tool '${tool}' is no binding of group ${chosen} in ${file}; the known bindings are: ${listed}"
          "name a binding in TOOLS, or add the tool to ocx.toml"
        )
      endif()
    endforeach()
  endif()
endfunction()

# --- Target form and ROOT: reading an EnvVars report -------------------------

# Reads the EnvVars report <json> into the caller's scope: __rows (every PATH row),
# __pkg_rows (those with a package), __nopkg_rows (project [env] rows and shim
# directories), __prefix_rows (CMAKE_PREFIX_PATH rows), __names (binaries then
# entrypoints) and __deferred (advisories or entry points). Unknown properties
# and row kinds are ignored.
function(__ocx_t_parse_env json)
  set(rows "")
  set(pkg_rows "")
  set(nopkg_rows "")
  set(prefix_rows "")
  set(names "")
  set(deferred FALSE)
  string(JSON n ERROR_VARIABLE err LENGTH "${json}" items)
  if(err)
    __ocx_refuse(
      "ocx printed no EnvVars report"
      "run the same ocx command by hand and check its output"
    )
  endif()
  if(n GREATER 0)
    math(EXPR last "${n} - 1")
    foreach(i RANGE ${last})
      string(JSON key ERROR_VARIABLE err GET "${json}" items ${i} key)
      if(err)
        continue()
      endif()
      string(JSON value ERROR_VARIABLE err GET "${json}" items ${i} value)
      if(err)
        continue()
      endif()
      string(JSON pkg ERROR_VARIABLE no_pkg GET "${json}" items ${i} package)
      string(TOUPPER "${key}" key)
      if(key STREQUAL "PATH" OR key STREQUAL "CMAKE_PREFIX_PATH")
        __ocx_t_nosemi("a ${key} row of the ocx report" "${value}")
      endif()
      if(key STREQUAL "PATH")
        list(APPEND rows "${value}")
        if(no_pkg)
          list(APPEND nopkg_rows "${value}")
        else()
          list(APPEND pkg_rows "${value}")
        endif()
      elseif(key STREQUAL "CMAKE_PREFIX_PATH")
        list(APPEND prefix_rows "${value}")
      endif()
    endforeach()
  endif()
  foreach(kind IN ITEMS binaries entrypoints)
    string(JSON n ERROR_VARIABLE err LENGTH "${json}" ${kind})
    if(NOT err AND n GREATER 0)
      math(EXPR last "${n} - 1")
      foreach(i RANGE ${last})
        string(JSON tool ERROR_VARIABLE err GET "${json}" ${kind} ${i} name)
        if(NOT err)
          list(APPEND names "${tool}")
        endif()
      endforeach()
    endif()
  endforeach()
  list(REMOVE_DUPLICATES names)
  string(JSON n ERROR_VARIABLE err LENGTH "${json}" advisories)
  if(NOT err AND n GREATER 0)
    set(deferred TRUE)
  endif()
  # An entry-point package is a launcher that starts ocx, deferred or not.
  string(JSON n ERROR_VARIABLE err LENGTH "${json}" entrypoints)
  if(NOT err AND n GREATER 0)
    set(deferred TRUE)
  endif()
  set(__rows "${rows}" PARENT_SCOPE)
  set(__pkg_rows "${pkg_rows}" PARENT_SCOPE)
  set(__nopkg_rows "${nopkg_rows}" PARENT_SCOPE)
  set(__prefix_rows "${prefix_rows}" PARENT_SCOPE)
  set(__names "${names}" PARENT_SCOPE)
  set(__deferred "${deferred}" PARENT_SCOPE)
endfunction()

# One warning per configure: a deferred package or an entry point leaves a shim behind a target.
function(__ocx_t_warn_deferred name)
  get_property(warned GLOBAL PROPERTY __OCX_DEFERRED_WARNED)
  if(warned)
    return()
  endif()
  set_property(GLOBAL PROPERTY __OCX_DEFERRED_WARNED TRUE)
  message(
    WARNING
    "find_ocx: ${name}: some ${name}:: targets are shims, because a package is deferred (lazy mode) or an entry-point launcher. "
    "A shim needs OCX_BINARY_PIN or ocx on PATH, and the same OCX_HOME, in the build's environment. "
    "It starts ocx with the build's raw environment: an ambient OCX_NO_VERIFY or OCX_ALLOW_YANKED reaches it, and the build-tool defaults do not. "
    "The exec form ${name}_EXEC needs none of this."
  )
endfunction()

# Creates <name>::<tool> for every located tool of the report <json>. <tools_var> names
# the variable holding the filter; when it is defined, a tool that is not found is refused.
function(__ocx_t_targets name json tools_var)
  set(tools ${${tools_var}})
  __ocx_t_parse_env("${json}")
  if(__deferred)
    __ocx_t_warn_deferred("${name}")
  endif()
  set(wanted ${__names})
  set(nopkg_dirs "")
  foreach(row IN LISTS __nopkg_rows)
    file(TO_CMAKE_PATH "${row}" row)
    string(REGEX REPLACE "/+$" "" row "${row}")
    list(APPEND nopkg_dirs "${row}")
  endforeach()
  if(DEFINED ${tools_var})
    set(wanted ${tools})
  endif()
  foreach(tool IN LISTS wanted)
    unset(found)
    if(NOT "${__rows}" STREQUAL "" AND "${tool}" IN_LIST __names)
      find_program(
        found
        NAMES "${tool}"
        PATHS ${__rows}
        NO_DEFAULT_PATH
        NO_CMAKE_FIND_ROOT_PATH
        NO_CACHE
      )
    endif()
    if(NOT found)
      if(DEFINED ${tools_var})
        string(REPLACE ";" ", " listed "${__names}")
        __ocx_refuse(
          "tool '${tool}' of ${name} was not found in the reported PATH rows; the reported tools are: ${listed}"
          "name a tool ocx reports in TOOLS, or drop TOOLS"
        )
      endif()
      message(VERBOSE "find_ocx: ${name}: '${tool}' is not in the reported PATH rows, no target")
      continue()
    endif()
    if(NOT tool MATCHES "^[A-Za-z0-9_.+-]+$")
      if(DEFINED ${tools_var})
        __ocx_refuse(
          "tool '${tool}' cannot be a target name"
          "leave it out of TOOLS and run it through ${name}_EXEC"
        )
      endif()
      continue()
    endif()
    # A tool found in a row that carries no package sits in a shim directory.
    get_filename_component(found_dir "${found}" DIRECTORY)
    if("${found_dir}" IN_LIST nopkg_dirs)
      __ocx_t_warn_deferred("${name}")
    endif()
    if(TARGET ${name}::${tool})
      # The imported target is global, so a second project must not repoint it.
      get_target_property(bound ${name}::${tool} IMPORTED_LOCATION)
      if(NOT "${bound}" STREQUAL "${found}")
        __ocx_refuse(
          "target ${name}::${tool} is already bound to ${bound}, and this call found ${found}"
          "use a distinct <name> for each project or package set"
        )
      endif()
    else()
      add_executable(${name}::${tool} IMPORTED GLOBAL)
    endif()
    set_target_properties(${name}::${tool} PROPERTIES IMPORTED_LOCATION "${found}")
  endforeach()
endfunction()

# The text of the fix for a package that has no content yet.
set(
  __OCX_T_DEFER_HINT
  "pass LAZY_MODE never on this call, or set the package's own lazy mode to never, so that ocx installs the package"
)
set_property(GLOBAL PROPERTY __OCX_T_DEFER_HINT "${__OCX_T_DEFER_HINT}")

# <out> = the prefixes of the rows named by the variables <path_rows_var> (PATH
# rows) and <prefix_rows_var> (CMAKE_PREFIX_PATH rows): the latter as given,
# for each PATH row its parent when the last segment is bin and the row itself
# otherwise. A row that does not exist means a deferred package and is refused.
function(__ocx_t_prefixes out name path_rows_var prefix_rows_var)
  __ocx_t_constants()
  set(prefixes "")
  foreach(row IN LISTS ${prefix_rows_var})
    if(NOT IS_DIRECTORY "${row}")
      __ocx_refuse(
        "${name}: the CMAKE_PREFIX_PATH row ${row} does not exist"
        "${__OCX_T_DEFER_HINT}"
      )
    endif()
    list(APPEND prefixes "${row}")
  endforeach()
  foreach(row IN LISTS ${path_rows_var})
    if(NOT IS_DIRECTORY "${row}")
      __ocx_refuse(
        "${name}: the package is deferred, its PATH row ${row} does not exist yet"
        "${__OCX_T_DEFER_HINT}"
      )
    endif()
    string(REGEX REPLACE "[/\\]+$" "" trimmed "${row}")
    get_filename_component(last "${trimmed}" NAME)
    if(last STREQUAL "bin")
      get_filename_component(trimmed "${trimmed}" DIRECTORY)
    endif()
    list(APPEND prefixes "${trimmed}")
  endforeach()
  list(REMOVE_DUPLICATES prefixes)
  set(${out} "${prefixes}" PARENT_SCOPE)
endfunction()

# Sets the cache entry <name>_ROOT, and drops <name>_DIR from the cache when the value changes.
# A PATH entry stores '/', so a Windows row with '\' is converted before the comparison: else every
# configure would drop <name>_DIR. KEY (the digests behind a root that is a project link) is compared
# too: a link keeps its path when the package changes, and file(REAL_PATH) does not resolve a Windows
# junction on CMake 3.25 and 3.31.
function(__ocx_t_set_root name prefixes)
  cmake_parse_arguments(PARSE_ARGV 2 arg "" "KEY" "")
  if(CMAKE_HOST_WIN32)
    string(REPLACE "\\" "/" prefixes "${prefixes}")
  endif()
  # An unset entry is read only behind DEFINED, so --warn-uninitialized stays quiet.
  set(old_prefixes "")
  if(DEFINED CACHE{${name}_ROOT})
    set(old_prefixes "$CACHE{${name}_ROOT}")
  endif()
  set(old_key "")
  if(DEFINED CACHE{__OCX_ROOT_KEY_${name}})
    set(old_key "$CACHE{__OCX_ROOT_KEY_${name}}")
  endif()
  set(changed FALSE)
  if(NOT old_prefixes STREQUAL prefixes)
    set(changed TRUE)
  endif()
  if(DEFINED arg_KEY AND NOT old_key STREQUAL arg_KEY)
    set(changed TRUE)
  endif()
  if(changed)
    unset(${name}_DIR CACHE)
  endif()
  set(${name}_ROOT "${prefixes}" CACHE PATH "Prefixes of the ocx package ${name}" FORCE)
  if(DEFINED arg_KEY)
    set(
      __OCX_ROOT_KEY_${name}
      "${arg_KEY}"
      CACHE INTERNAL
      "Package digests behind ${name}_ROOT"
      FORCE
    )
  endif()
endfunction()

# Sets the cache entry <name>_ROOT from the report <json>.
function(__ocx_t_root name json)
  __ocx_t_constants()
  __ocx_t_parse_env("${json}")
  __ocx_t_prefixes(prefixes "${name}" __pkg_rows __prefix_rows)
  if("${prefixes}" STREQUAL "")
    __ocx_refuse("${name}: ocx reported no prefix for the package" "${__OCX_T_DEFER_HINT}")
  endif()
  __ocx_t_set_root("${name}" "${prefixes}")
endfunction()

# --- ocx_project ------------------------------------------------------------

function(ocx_project)
  __ocx_t_constants()
  __ocx_t_removed(ocx_project "${ARGV}")
  # Whole arguments: the prefix is a list, so none may be empty or carry a semicolon.
  if(ARGC GREATER 0)
    math(EXPR last "${ARGC} - 1")
    foreach(i RANGE ${last})
      set(before "")
      if(i GREATER 0)
        math(EXPR previous "${i} - 1")
        set(before "${ARGV${previous}}")
      endif()
      __ocx_t_arg(ocx_project ${i} "${ARGV${i}}" "${before}")
    endforeach()
  endif()
  cmake_parse_arguments(PARSE_ARGV 0 arg "TARGETS" "FILE;LAZY_MODE" "GROUPS;TOOLS;EXEC_OPTIONS")
  # A keyword in the name slot would be parsed as the keyword it is.
  if(ARGC GREATER 0)
    set(
      keywords
      FILE
      LAZY_MODE
      GROUPS
      TOOLS
      EXEC_OPTIONS
      TARGETS
    )
    if("${ARGV0}" IN_LIST keywords)
      __ocx_refuse(
        "ocx_project: the name '${ARGV0}' is a keyword of the command"
        "give the name first and use a name that is no keyword, for example ocx_project(tools ...)"
      )
    endif()
  endif()
  # A list that expands to nothing is an absent keyword; the others need a value.
  list(REMOVE_ITEM arg_KEYWORDS_MISSING_VALUES GROUPS TOOLS EXEC_OPTIONS)
  if(arg_KEYWORDS_MISSING_VALUES)
    __ocx_refuse(
      "ocx_project: missing value for ${arg_KEYWORDS_MISSING_VALUES}"
      "give each keyword a value"
    )
  endif()
  if(NOT ARGC GREATER 0 OR NOT "${ARGV0}" STREQUAL "${arg_UNPARSED_ARGUMENTS}")
    __ocx_refuse(
      "ocx_project: expected exactly one name before the keywords, got: ${arg_UNPARSED_ARGUMENTS}"
      "use ocx_project(<name> [FILE f] [GROUPS g...] [TOOLS t...] [TARGETS] [LAZY_MODE m] [EXEC_OPTIONS o...])"
    )
  endif()
  set(name "${ARGV0}")
  if(NOT name MATCHES "^[A-Za-z][A-Za-z0-9_]*$" OR name STREQUAL "ocx")
    __ocx_refuse(
      "ocx_project: '${name}' is not a usable name"
      "use letters, digits and '_', and not 'ocx', which the bootstrap owns"
    )
  endif()
  __ocx_t_retire("${name}" "${arg_TOOLS}")
  if(arg_TARGETS AND CMAKE_SCRIPT_MODE_FILE)
    __ocx_refuse(
      "ocx_project: TARGETS needs a project, there are no targets under cmake -P"
      "drop TARGETS and run tools through ${name}_EXEC"
    )
  endif()

  __ocx_t_project_file(file dir "${arg_FILE}")
  __ocx_t_head(head entries TRUE)
  __ocx_t_status(report "${file}" "${dir}" entries)
  # With TARGETS, TOOLS names executables, which only the env report knows.
  set(check_tools TRUE)
  if(arg_TARGETS)
    set(check_tools FALSE)
  endif()
  __ocx_t_check_project("${report}" "${file}" "${dir}" ${check_tools} arg_GROUPS arg_TOOLS)

  set(group_flags "")
  foreach(group IN LISTS arg_GROUPS)
    list(APPEND group_flags -g "${group}")
  endforeach()
  set(lazy "")
  if(DEFINED arg_LAZY_MODE)
    set(lazy --lazy-mode "${arg_LAZY_MODE}")
  endif()
  set(
    exec_prefix
    ${head}
    --project
    "${file}"
    exec
    ${group_flags}
    ${lazy}
    ${arg_EXEC_OPTIONS}
    --
  )
  set(${name}_EXEC "${exec_prefix}" PARENT_SCOPE)
  set_property(GLOBAL PROPERTY "OCX_EXEC_${name}" "${exec_prefix}")

  if(NOT CMAKE_SCRIPT_MODE_FILE)
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${file}" "${dir}/ocx.lock")
  endif()

  if(arg_TARGETS)
    set(
      args
      --project
      "${file}"
      env
      ${group_flags}
      ${lazy}
    )
    __ocx_t_call(env_report env ${__OCX_T_INSTALL_TIMEOUT} "${dir}" entries args)
    __ocx_t_targets("${name}" "${env_report}" arg_TOOLS)
  endif()
endfunction()

# --- ocx_package ------------------------------------------------------------

function(ocx_package)
  __ocx_t_constants()
  __ocx_t_removed(ocx_package "${ARGV}")
  if(ARGC GREATER 0)
    math(EXPR last "${ARGC} - 1")
    foreach(i RANGE ${last})
      set(before "")
      if(i GREATER 0)
        math(EXPR previous "${i} - 1")
        set(before "${ARGV${previous}}")
      endif()
      __ocx_t_arg(ocx_package ${i} "${ARGV${i}}" "${before}")
    endforeach()
  endif()
  cmake_parse_arguments(
    PARSE_ARGV 0
    arg
    "TARGETS;ROOT"
    "PLATFORM;LAZY_MODE"
    "PACKAGES;TOOLS;EXEC_OPTIONS"
  )
  # A keyword in the name slot would be parsed as the keyword it is.
  if(ARGC GREATER 0)
    set(
      keywords
      PACKAGES
      TOOLS
      EXEC_OPTIONS
      PLATFORM
      LAZY_MODE
      TARGETS
      ROOT
    )
    if("${ARGV0}" IN_LIST keywords)
      __ocx_refuse(
        "ocx_package: the name '${ARGV0}' is a keyword of the command"
        "give the name first and use a name that is no keyword, for example ocx_package(tools ...)"
      )
    endif()
  endif()
  # A list that expands to nothing is an absent keyword; the others need a value.
  list(REMOVE_ITEM arg_KEYWORDS_MISSING_VALUES GROUPS TOOLS EXEC_OPTIONS)
  if(arg_KEYWORDS_MISSING_VALUES)
    __ocx_refuse(
      "ocx_package: missing value for ${arg_KEYWORDS_MISSING_VALUES}"
      "give each keyword a value"
    )
  endif()
  if(NOT ARGC GREATER 0 OR NOT "${ARGV0}" STREQUAL "${arg_UNPARSED_ARGUMENTS}")
    __ocx_refuse(
      "ocx_package: expected exactly one name before the keywords, got: ${arg_UNPARSED_ARGUMENTS}"
      "use ocx_package(<name> PACKAGES <id>... [TOOLS t...] [TARGETS] [ROOT] [PLATFORM p] [LAZY_MODE m] [EXEC_OPTIONS o...])"
    )
  endif()
  set(name "${ARGV0}")
  if(NOT name MATCHES "^[A-Za-z][A-Za-z0-9_]*$" OR name STREQUAL "ocx")
    __ocx_refuse(
      "ocx_package: '${name}' is not a usable name"
      "use letters, digits and '_', and not 'ocx', which the bootstrap owns"
    )
  endif()
  __ocx_t_retire("${name}" "${arg_TOOLS}")
  if(NOT arg_PACKAGES)
    __ocx_refuse(
      "ocx_package(${name}): PACKAGES is missing"
      "list at least one package identifier after PACKAGES"
    )
  endif()
  foreach(id IN LISTS arg_PACKAGES)
    if(id MATCHES "^-")
      __ocx_refuse(
        "ocx_package(${name}): the package '${id}' starts with '-', ocx would read it as an option"
        "put options in EXEC_OPTIONS, and give only package identifiers after PACKAGES"
      )
    endif()
  endforeach()
  if(DEFINED arg_PLATFORM AND NOT arg_ROOT)
    __ocx_refuse(
      "ocx_package(${name}): PLATFORM has no use without ROOT"
      "add ROOT, or drop PLATFORM"
    )
  endif()
  if(DEFINED arg_TOOLS AND NOT arg_TARGETS)
    __ocx_refuse(
      "ocx_package(${name}): TOOLS filters targets, and there are none"
      "add TARGETS, or drop TOOLS"
    )
  endif()
  if((arg_TARGETS OR arg_ROOT) AND CMAKE_SCRIPT_MODE_FILE)
    __ocx_refuse(
      "ocx_package(${name}): TARGETS and ROOT need a project, they have no meaning under cmake -P"
      "drop them and run tools through ${name}_EXEC"
    )
  endif()

  __ocx_t_head(head entries FALSE)
  set(lazy "")
  if(DEFINED arg_LAZY_MODE)
    set(lazy --lazy-mode "${arg_LAZY_MODE}")
  endif()
  set(
    exec_prefix
    ${head}
    package
    exec
    ${lazy}
    ${arg_EXEC_OPTIONS}
    ${arg_PACKAGES}
    --
  )
  set(${name}_EXEC "${exec_prefix}" PARENT_SCOPE)
  set_property(GLOBAL PROPERTY "OCX_EXEC_${name}" "${exec_prefix}")

  # One `package env` serves both TARGETS and ROOT unless PLATFORM sets them apart.
  set(root_report "")
  set(targets_report "")
  if(arg_ROOT)
    set(platform "")
    if(DEFINED arg_PLATFORM)
      set(platform -p "${arg_PLATFORM}")
    endif()
    set(
      args
      package
      env
      ${platform}
      ${lazy}
      ${arg_PACKAGES}
    )
    __ocx_t_call(root_report "package env" ${__OCX_T_INSTALL_TIMEOUT} "" entries args)
    if(arg_TARGETS AND NOT DEFINED arg_PLATFORM)
      set(targets_report "${root_report}")
    endif()
  endif()
  if(arg_TARGETS AND "${targets_report}" STREQUAL "")
    set(args package env ${lazy} ${arg_PACKAGES})
    __ocx_t_call(targets_report "package env" ${__OCX_T_INSTALL_TIMEOUT} "" entries args)
  endif()
  if(arg_ROOT)
    __ocx_t_root("${name}" "${root_report}")
  endif()
  if(arg_TARGETS)
    __ocx_t_targets("${name}" "${targets_report}" arg_TOOLS)
  endif()
endfunction()

# The one ocx env of a configure, per project file, groups, lazy mode and env
# entries (the policy among them: a call that ran with verification off is not reused).
function(
  __ocx_s_env
  out
  file
  dir
  entries
  groups
  lazy_mode
)
  __ocx_t_constants()
  string(REPLACE ";" "," key "${file}|${groups}|${lazy_mode}|${entries}")
  get_property(memo GLOBAL PROPERTY "__OCX_S_ENV:${key}")
  if("${memo}" STREQUAL "")
    set(args --project "${file}" env)
    foreach(group IN LISTS groups)
      list(APPEND args -g "${group}")
    endforeach()
    if(NOT "${lazy_mode}" STREQUAL "")
      list(APPEND args --lazy-mode "${lazy_mode}")
    endif()
    __ocx_t_call(memo env ${__OCX_T_INSTALL_TIMEOUT} "${dir}" entries args)
    set_property(GLOBAL PROPERTY "__OCX_S_ENV:${key}" "${memo}")
  endif()
  set(${out} "${memo}" PARENT_SCOPE)
endfunction()

# Refuses a call that is not inside the first project() call of a project.
function(__ocx_s_context command)
  if(CMAKE_SCRIPT_MODE_FILE)
    __ocx_refuse(
      "${command}() needs a project, it has no meaning under cmake -P"
      "call it in a top-level include file that CMAKE_PROJECT_TOP_LEVEL_INCLUDES lists, in a configure"
    )
  endif()
  set(project "")
  if(DEFINED PROJECT_NAME)
    set(project "${PROJECT_NAME}")
  endif()
  if("${project}" STREQUAL "CMAKE_TRY_COMPILE")
    __ocx_refuse(
      "${command}() ran inside a try_compile project"
      "remove CMAKE_PROJECT_TOP_LEVEL_INCLUDES from CMAKE_TRY_COMPILE_PLATFORM_VARIABLES"
    )
  endif()
  set_property(GLOBAL PROPERTY __OCX_INCLUDE_ROUTE TRUE)
  get_property(languages GLOBAL PROPERTY ENABLED_LANGUAGES)
  if("${project}" STREQUAL "" OR NOT "${languages}" STREQUAL "")
    __ocx_refuse(
      "${command}() was called outside the first project() call, where only a top-level include file runs"
      "call it in a file listed in CMAKE_PROJECT_TOP_LEVEL_INCLUDES (a preset's cacheVariables or -D), not in a CMakeLists.txt"
    )
  endif()
endfunction()

# Checks the arguments both commands share; reads the arg_* variables that the caller's
# cmake_parse_arguments() set.
function(__ocx_s_args command)
  if(NOT "${arg_UNPARSED_ARGUMENTS}" STREQUAL "")
    __ocx_refuse(
      "${command}: unexpected arguments: ${arg_UNPARSED_ARGUMENTS}"
      "use ${command}([FILE f] GROUPS g... [LAZY_MODE m])"
    )
  endif()
  if(NOT "${arg_KEYWORDS_MISSING_VALUES}" STREQUAL "")
    __ocx_refuse(
      "${command}: missing value for ${arg_KEYWORDS_MISSING_VALUES}"
      "give each keyword a value"
    )
  endif()
  if(NOT DEFINED arg_GROUPS)
    __ocx_refuse(
      "${command}: GROUPS is missing"
      "name the groups of the project file to use, for example ${command}(GROUPS default)"
    )
  endif()
endfunction()

# Project file, status, lock and group checks, and the entries of the env call.
function(
  __ocx_s_prepare
  file_out
  dir_out
  report_out
  entries_out
  given
  groups_var
)
  if("${given}" STREQUAL "")
    set(given "${CMAKE_SOURCE_DIR}")
  endif()
  get_filename_component(given "${given}" ABSOLUTE BASE_DIR "${CMAKE_SOURCE_DIR}")
  __ocx_t_project_file(file dir "${given}")
  __ocx_t_head(head entries TRUE)
  __ocx_t_status(report "${file}" "${dir}" entries)
  set(__ocx_s_no_tools "")
  __ocx_t_check_project("${report}" "${file}" "${dir}" FALSE ${groups_var} __ocx_s_no_tools)
  set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${file}" "${dir}/ocx.lock")
  set(${file_out} "${file}" PARENT_SCOPE)
  set(${dir_out} "${dir}" PARENT_SCOPE)
  set(${report_out} "${report}" PARENT_SCOPE)
  set(${entries_out} "${entries}" PARENT_SCOPE)
endfunction()

# --- ocx_toolchain ----------------------------------------------------------

function(ocx_toolchain)
  __ocx_t_removed(ocx_toolchain "${ARGV}")
  __ocx_s_context(ocx_toolchain)
  get_property(called GLOBAL PROPERTY __OCX_S_TOOLCHAIN_CALLED)
  if(called)
    __ocx_refuse(
      "ocx_toolchain() was already called in this configure"
      "call it once, with every group in GROUPS"
    )
  endif()
  # Whole arguments: the prefix of a command is a list, so none may be empty or hold a semicolon.
  if(ARGC GREATER 0)
    math(EXPR last "${ARGC} - 1")
    foreach(i RANGE ${last})
      set(before "")
      if(i GREATER 0)
        math(EXPR previous "${i} - 1")
        set(before "${ARGV${previous}}")
      endif()
      __ocx_t_arg(ocx_toolchain ${i} "${ARGV${i}}" "${before}")
    endforeach()
  endif()
  cmake_parse_arguments(PARSE_ARGV 0 arg "" "FILE;LAZY_MODE" "GROUPS")
  __ocx_s_args(ocx_toolchain)

  __ocx_s_prepare(file dir report entries "${arg_FILE}" arg_GROUPS)
  __ocx_s_env(json "${file}" "${dir}" "${entries}" "${arg_GROUPS}" "${arg_LAZY_MODE}")
  __ocx_t_parse_env("${json}")
  __ocx_t_prefixes(prefixes "ocx_toolchain" __pkg_rows __prefix_rows)

  # Prepend to the caller's lists; an unset one is read only behind DEFINED.
  set(program_path ${__rows})
  if(DEFINED CMAKE_PROGRAM_PATH)
    list(APPEND program_path ${CMAKE_PROGRAM_PATH})
  endif()
  set(prefix_path ${prefixes})
  if(DEFINED CMAKE_PREFIX_PATH)
    list(APPEND prefix_path ${CMAKE_PREFIX_PATH})
  endif()
  set(CMAKE_PROGRAM_PATH "${program_path}" PARENT_SCOPE)
  set(CMAKE_PREFIX_PATH "${prefix_path}" PARENT_SCOPE)
  set_property(GLOBAL PROPERTY __OCX_S_TOOLCHAIN_CALLED TRUE)
  message(VERBOSE "find_ocx: ocx_toolchain: program path ${__rows}, prefix path ${prefixes}")
endfunction()

# --- ocx_dependency_provider ------------------------------------------------

function(ocx_provide_dependency served method name)
  set(${served} FALSE PARENT_SCOPE)
  get_property(configured GLOBAL PROPERTY __OCX_S_PROVIDER_FILE SET)
  if(NOT configured)
    __ocx_refuse(
      "ocx_provide_dependency() has no groups to serve"
      "call ocx_dependency_provider(GROUPS <group>...) first, in the top-level include file"
    )
  endif()
  get_property(bindings GLOBAL PROPERTY __OCX_S_PROVIDER_BINDINGS)
  if(NOT "${method}" STREQUAL "FIND_PACKAGE" OR NOT "${name}" IN_LIST bindings)
    return()
  endif()
  get_property(file GLOBAL PROPERTY __OCX_S_PROVIDER_FILE)
  get_property(dir GLOBAL PROPERTY __OCX_S_PROVIDER_DIR)
  get_property(groups GLOBAL PROPERTY __OCX_S_PROVIDER_GROUPS)
  get_property(lazy_mode GLOBAL PROPERTY __OCX_S_PROVIDER_LAZY_MODE)

  # The digests of the binding in the status report, over every selected group and platform.
  __ocx_t_head(head entries TRUE)
  __ocx_t_status(report "${file}" "${dir}" entries)
  set(digests "")
  foreach(group IN LISTS groups)
    __ocx_t_members(
      platforms
      "${report}"
      groups
      "${group}"
      tools
      "${name}"
      platform_digests
    )
    foreach(platform IN LISTS platforms)
      string(
        JSON digest
        ERROR_VARIABLE err
        GET "${report}"
        groups
        "${group}"
        tools
        "${name}"
        platform_digests
        "${platform}"
      )
      if(NOT err)
        list(APPEND digests "${digest}")
      endif()
    endforeach()
  endforeach()

  __ocx_s_env(json "${file}" "${dir}" "${entries}" "${groups}" "${lazy_mode}")
  # Keep the rows whose package digest, the part after '@', belongs to the binding.
  set(path_rows "")
  set(prefix_rows "")
  string(JSON count ERROR_VARIABLE err LENGTH "${json}" items)
  if(err)
    __ocx_refuse(
      "ocx printed no EnvVars report"
      "run the same ocx command by hand and check its output"
    )
  endif()
  if(count GREATER 0)
    math(EXPR last "${count} - 1")
    foreach(i RANGE ${last})
      string(JSON package ERROR_VARIABLE err GET "${json}" items ${i} package)
      if(err OR NOT package MATCHES "@([^@]+)$")
        continue()
      endif()
      # CMAKE_MATCH_1 is read in a second if(): an if() expands its arguments before it matches.
      set(digest "${CMAKE_MATCH_1}")
      if(NOT digest IN_LIST digests)
        continue()
      endif()
      string(JSON key ERROR_VARIABLE err GET "${json}" items ${i} key)
      string(JSON value ERROR_VARIABLE err2 GET "${json}" items ${i} value)
      if(err OR err2)
        continue()
      endif()
      string(TOUPPER "${key}" key)
      if(key STREQUAL "PATH")
        list(APPEND path_rows "${value}")
      elseif(key STREQUAL "CMAKE_PREFIX_PATH")
        list(APPEND prefix_rows "${value}")
      endif()
    endforeach()
  endif()
  __ocx_t_prefixes(prefixes "find_package(${name})" path_rows prefix_rows)
  if("${prefixes}" STREQUAL "")
    __ocx_refuse(
      "find_package(${name}): ocx reported no PATH or CMAKE_PREFIX_PATH row for the binding ${name}"
      "give the package of ${name} such a row, or leave its group out of GROUPS so that CMake searches for ${name} itself"
    )
  endif()
  # A project link keeps its path when the package behind the binding changes: the root is
  # resolved to the package, and the digests are compared as well (see __ocx_t_set_root).
  set(resolved_prefixes "")
  foreach(prefix IN LISTS prefixes)
    file(REAL_PATH "${prefix}" resolved)
    list(APPEND resolved_prefixes "${resolved}")
  endforeach()
  list(REMOVE_DUPLICATES resolved_prefixes)
  list(SORT digests)
  __ocx_t_set_root("${name}" "${resolved_prefixes}" KEY "${digests}")
  message(
    VERBOSE
    "find_ocx: find_package(${name}) is served from the binding ${name}: ${resolved_prefixes}"
  )
  set(${served} TRUE PARENT_SCOPE)
endfunction()

# A macro, so that find_package() runs in the caller's scope and its variables survive.
macro(__ocx_s_provider method name)
  ocx_provide_dependency(__ocx_s_served "${method}" "${name}")
  if(__ocx_s_served)
    find_package("${name}" ${ARGN} BYPASS_PROVIDER)
  endif()
  unset(__ocx_s_served)
endmacro()

function(ocx_dependency_provider)
  __ocx_t_removed(ocx_dependency_provider "${ARGV}")
  __ocx_s_context(ocx_dependency_provider)
  get_property(called GLOBAL PROPERTY __OCX_S_PROVIDER_FILE SET)
  if(called)
    __ocx_refuse(
      "ocx_dependency_provider() was already called in this configure"
      "call it once, with every group in GROUPS"
    )
  endif()
  # Whole arguments: the prefix of a command is a list, so none may be empty or hold a semicolon.
  if(ARGC GREATER 0)
    math(EXPR last "${ARGC} - 1")
    foreach(i RANGE ${last})
      set(before "")
      if(i GREATER 0)
        math(EXPR previous "${i} - 1")
        set(before "${ARGV${previous}}")
      endif()
      __ocx_t_arg(ocx_dependency_provider ${i} "${ARGV${i}}" "${before}")
    endforeach()
  endif()
  cmake_parse_arguments(PARSE_ARGV 0 arg "" "FILE;LAZY_MODE" "GROUPS")
  __ocx_s_args(ocx_dependency_provider)

  __ocx_s_prepare(file dir report entries "${arg_FILE}" arg_GROUPS)
  set(bindings "")
  foreach(group IN LISTS arg_GROUPS)
    __ocx_t_members(members "${report}" groups "${group}" tools)
    list(APPEND bindings ${members})
  endforeach()
  list(REMOVE_DUPLICATES bindings)
  set_property(GLOBAL PROPERTY __OCX_S_PROVIDER_FILE "${file}")
  set_property(GLOBAL PROPERTY __OCX_S_PROVIDER_DIR "${dir}")
  set_property(GLOBAL PROPERTY __OCX_S_PROVIDER_GROUPS "${arg_GROUPS}")
  set_property(GLOBAL PROPERTY __OCX_S_PROVIDER_LAZY_MODE "${arg_LAZY_MODE}")
  set_property(GLOBAL PROPERTY __OCX_S_PROVIDER_BINDINGS "${bindings}")
  cmake_language(SET_DEPENDENCY_PROVIDER __ocx_s_provider SUPPORTED_METHODS FIND_PACKAGE)
  message(VERBOSE "find_ocx: ocx_dependency_provider: serves ${bindings}")
endfunction()

# <core> and <pre> = X.Y.Z and the prerelease suffix of <text>, both empty when it is no such version.
function(__ocx_su_version core pre text)
  if(text MATCHES "^([0-9]+\\.[0-9]+\\.[0-9]+)(-[^+]*)?(\\+.*)?$")
    set(${core} "${CMAKE_MATCH_1}" PARENT_SCOPE)
    set(${pre} "${CMAKE_MATCH_2}" PARENT_SCOPE)
  else()
    set(${core} "" PARENT_SCOPE)
    set(${pre} "" PARENT_SCOPE)
  endif()
endfunction()

function(ocx_self_update)
  __ocx_refuse(
    "ocx_self_update was removed in find_ocx 0.5"
    "use ocx_module_update(), which runs in script mode only: cmake [-DOCX_MODULE_UPDATE_VERSION=vX.Y.Z] -P <dir>/ocx.cmake"
  )
endfunction()

function(ocx_module_update)
  __ocx_t_removed_variables()
  if(ARGC GREATER 0)
    __ocx_refuse(
      "ocx_module_update: unexpected arguments: ${ARGV}"
      "call ocx_module_update() without arguments"
    )
  endif()
  if(NOT CMAKE_SCRIPT_MODE_FILE)
    __ocx_refuse(
      "ocx_module_update rewrites the module files and runs in script mode only"
      "run cmake [-DOCX_MODULE_UPDATE_VERSION=vX.Y.Z] -P <dir>/ocx.cmake"
    )
  endif()
  get_property(module_file GLOBAL PROPERTY __OCX_MODULE_FILE)
  get_property(module_version GLOBAL PROPERTY __OCX_MODULE_VERSION)
  get_filename_component(module_dir "${module_file}" DIRECTORY)
  if(module_file MATCHES ";")
    __ocx_refuse(
      "the module path '${module_file}' holds a semicolon"
      "move the module to a path without one"
    )
  endif()

  # Knobs and every URL, before the first request. The two __OCX_MODULE_UPDATE_* names
  # are test seams, not knobs; they pass the same URL check.
  __ocx_knob(explicit OCX_MODULE_UPDATE_VERSION)
  __ocx_knob(mirror OCX_MODULE_UPDATE_URL)
  __ocx_knob(releases __OCX_MODULE_UPDATE_RELEASES_URL)
  __ocx_knob(api __OCX_MODULE_UPDATE_API_URL)
  if(DEFINED mirror)
    set(origin "${mirror}")
    set(origin_name OCX_MODULE_UPDATE_URL)
  elseif(DEFINED releases)
    set(origin "${releases}")
    set(origin_name __OCX_MODULE_UPDATE_RELEASES_URL)
  else()
    set(origin "https://github.com/ocx-sh/find_ocx/releases/download")
    set(origin_name "the release URL")
  endif()
  __ocx_url_check("${origin}" "${origin_name}")
  if(NOT DEFINED api)
    set(api "https://api.github.com/repos/ocx-sh/find_ocx/releases/latest")
  endif()
  # Same shape as OCX_INSTALL_MIRROR_URL: a fragment is dropped, a query follows the file name.
  string(REGEX REPLACE "#.*$" "" base "${origin}")
  set(query "")
  string(FIND "${base}" "?" question)
  if(question GREATER -1)
    math(EXPR after "${question} + 1")
    string(SUBSTRING "${base}" ${after} -1 query)
    string(SUBSTRING "${base}" 0 ${question} base)
    set(query "?${query}")
  endif()
  string(REGEX REPLACE "/+$" "" base "${base}")

  set(tag "")
  if(DEFINED explicit)
    set(tag "${explicit}")
    if(NOT tag MATCHES "^v")
      set(tag "v${tag}")
    endif()
  elseif(DEFINED mirror)
    __ocx_refuse(
      "OCX_MODULE_UPDATE_URL is set without OCX_MODULE_UPDATE_VERSION, and a mirror does not serve the releases API"
      "pass -DOCX_MODULE_UPDATE_VERSION=vX.Y.Z"
    )
  else()
    __ocx_url_check("${api}" "the releases API URL")
  endif()
  # The tag becomes one URL path segment.
  if(NOT tag STREQUAL "" AND NOT tag MATCHES "^v[0-9][A-Za-z0-9._+-]*$")
    __ocx_refuse("'${tag}' is not a find_ocx release tag" "pass a tag such as v1.2.3")
  endif()

  # The CA bundle is checked before anything is staged.
  __ocx_ca_bundle(unused_ca)

  # Staging beside the target: the final moves stay on one filesystem.
  set(stage "${module_dir}/.ocx-module-update-tmp")
  file(REMOVE_RECURSE "${stage}")
  execute_process(
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${stage}"
    RESULT_VARIABLE made
    OUTPUT_QUIET
    ERROR_QUIET
  )
  if(NOT made EQUAL 0)
    __ocx_refuse(
      "cannot write in ${module_dir}"
      "make the directory writable, or run the update as the user that owns the module files"
    )
  endif()

  if(tag STREQUAL "")
    __ocx_fetch("${api}" "${stage}/latest.json" "the latest release record" CLEAN "${stage}")
    file(SIZE "${stage}/latest.json" api_size)
    if(api_size GREATER 1048576)
      __ocx_fetch_refuse(
        "${stage}"
        "the latest release record is larger than 1 MiB"
        "pass -DOCX_MODULE_UPDATE_VERSION=vX.Y.Z"
      )
    endif()
    file(READ "${stage}/latest.json" api_json)
    string(JSON tag ERROR_VARIABLE err GET "${api_json}" tag_name)
    if(err OR NOT tag MATCHES "^v[0-9][A-Za-z0-9._+-]*$")
      __ocx_fetch_refuse(
        "${stage}"
        "the latest release record names no find_ocx release tag"
        "pass -DOCX_MODULE_UPDATE_VERSION=vX.Y.Z"
      )
    endif()
  endif()

  # SHA256SUMS is the trust root. The character set check keeps ';' and brackets out
  # of the list below; file(READ) turns CRLF into LF, so a length that differs from the
  # file size refuses a CR. The regex stops at a NUL, so the hex read refuses one.
  set(release "${base}/${tag}")
  __ocx_fetch(
    "${release}/SHA256SUMS${query}"
    "${stage}/SHA256SUMS"
    "the release checksums"
    CLEAN "${stage}"
  )
  file(SIZE "${stage}/SHA256SUMS" sums_size)
  file(READ "${stage}/SHA256SUMS" sums)
  file(READ "${stage}/SHA256SUMS" sums_hex HEX)
  string(LENGTH "${sums}" sums_length)
  if(
    sums_size GREATER 4096
    OR NOT sums_length EQUAL sums_size
    OR sums MATCHES "[^0-9a-zA-Z .*\n]"
    OR NOT sums_hex MATCHES "^(0[1-9a-f]|[1-9a-f][0-9a-f])*$"
  )
    __ocx_fetch_refuse(
      "${stage}"
      "the release SHA256SUMS is not a plain checksum list"
      "use the SHA256SUMS of a find_ocx release"
    )
  endif()
  string(REGEX REPLACE "\n$" "" sums "${sums}")
  string(REPLACE "\n" ";" sum_lines "${sums}")
  set(sha_ocx.cmake "")
  set(sha_Findocx.cmake "")
  foreach(line IN LISTS sum_lines)
    set(ok FALSE)
    if(line MATCHES "^([0-9a-f]+) [ *](ocx\\.cmake|Findocx\\.cmake)$")
      set(digest "${CMAKE_MATCH_1}")
      set(name "${CMAKE_MATCH_2}")
      string(LENGTH "${digest}" digits)
      if(digits EQUAL 64 AND "${sha_${name}}" STREQUAL "")
        set(sha_${name} "${digest}")
        set(ok TRUE)
      endif()
    endif()
    if(NOT ok)
      __ocx_fetch_refuse(
        "${stage}"
        "the release SHA256SUMS holds a line that is not '<64 lowercase hex digits> <ocx.cmake or Findocx.cmake>', or repeats one"
        "use the SHA256SUMS of a find_ocx release"
      )
    endif()
  endforeach()
  if(sha_ocx.cmake STREQUAL "" OR sha_Findocx.cmake STREQUAL "")
    __ocx_fetch_refuse(
      "${stage}"
      "the release SHA256SUMS lacks a line for ocx.cmake or Findocx.cmake"
      "use the SHA256SUMS of a find_ocx release"
    )
  endif()

  # Each file is hashed by __ocx_fetch between download and use.
  foreach(name ocx.cmake Findocx.cmake)
    __ocx_fetch(
      "${release}/${name}${query}"
      "${stage}/${name}"
      "the release file ${name}"
      SHA256 "${sha_${name}}"
      CLEAN "${stage}"
    )
  endforeach()

  file(
    STRINGS "${stage}/ocx.cmake"
    version_line
    REGEX "^set\\(__OCX_MODULE_VERSION \""
    LIMIT_COUNT 1
  )
  if(NOT version_line MATCHES "^set\\(__OCX_MODULE_VERSION \"([^\"]*)\"\\)$")
    __ocx_fetch_refuse(
      "${stage}"
      "the release ocx.cmake states no module version"
      "use a find_ocx release"
    )
  endif()
  set(new_version "${CMAKE_MATCH_1}")
  __ocx_su_version(new_core new_pre "${new_version}")
  __ocx_su_version(old_core old_pre "${module_version}")
  if(new_core STREQUAL "")
    __ocx_fetch_refuse(
      "${stage}"
      "the release ocx.cmake states the module version '${new_version}', which is not X.Y.Z"
      "use a find_ocx release"
    )
  endif()
  if(NOT "v${new_version}" STREQUAL "${tag}")
    __ocx_fetch_refuse(
      "${stage}"
      "release ${tag} holds module ${new_version}, whose version is not the tag"
      "use a find_ocx release, whose tag equals its module version"
    )
  endif()
  # shortcut: a prerelease is never ordered against another prerelease, only below its release.
  if(NOT DEFINED explicit AND NOT old_core STREQUAL "")
    if(
      "${new_core}" VERSION_LESS "${old_core}"
      OR
        (
          "${new_core}" VERSION_EQUAL "${old_core}"
          AND NOT new_pre STREQUAL ""
          AND old_pre STREQUAL ""
        )
    )
      __ocx_fetch_refuse(
        "${stage}"
        "release ${tag} holds module ${new_version}, lower than the running ${module_version}"
        "pass -DOCX_MODULE_UPDATE_VERSION=${tag} to install it anyway"
      )
    endif()
  endif()
  message(STATUS "find_ocx: ${module_version} -> ${new_version} (${tag})")

  set(names ocx.cmake)
  set(targets "${module_file}")
  if(EXISTS "${module_dir}/Findocx.cmake")
    list(APPEND names Findocx.cmake)
    list(APPEND targets "${module_dir}/Findocx.cmake")
  else()
    message(
      STATUS
      "find_ocx: no Findocx.cmake next to this file, skipped (ocx.cmake-only vendoring is supported)"
    )
  endif()

  # Both old files are saved first; the new ones then replace them one by one,
  # and a failed move puts the earlier ones back. Replacing the running script is
  # safe: CMake has parsed the whole listfile before it runs.
  foreach(name target IN ZIP_LISTS names targets)
    file(COPY_FILE "${target}" "${stage}/old-${name}" RESULT saved)
    if(NOT "${saved}" STREQUAL "0")
      __ocx_fetch_refuse(
        "${stage}"
        "cannot save ${target} before replacing it (${saved})"
        "make the file a readable regular file"
      )
    endif()
  endforeach()
  set(done_names "")
  set(done_targets "")
  foreach(name target IN ZIP_LISTS names targets)
    file(RENAME "${stage}/${name}" "${target}" RESULT moved)
    if(NOT "${moved}" STREQUAL "0")
      set(restored TRUE)
      foreach(back back_target IN ZIP_LISTS done_names done_targets)
        file(RENAME "${stage}/old-${back}" "${back_target}" RESULT put_back)
        if(NOT "${put_back}" STREQUAL "0")
          set(restored FALSE)
        endif()
      endforeach()
      if(restored)
        __ocx_fetch_refuse(
          "${stage}"
          "cannot replace ${target} (${moved}); the old files are back in place"
          "make the directory writable"
        )
      endif()
      __ocx_refuse(
        "cannot replace ${target} (${moved}) and could not restore all old files, which are saved in ${stage}"
        "copy the old-* files from ${stage} over the module files"
      )
    endif()
    list(APPEND done_names "${name}")
    list(APPEND done_targets "${target}")
  endforeach()
  file(REMOVE_RECURSE "${stage}")
endfunction()

cmake_policy(POP)

# `cmake -P ocx.cmake` runs the update. An include() from another script leaves
# CMAKE_SCRIPT_MODE_FILE at the outer script, so a plain include never does.
if(CMAKE_SCRIPT_MODE_FILE AND CMAKE_SCRIPT_MODE_FILE STREQUAL CMAKE_CURRENT_LIST_FILE)
  ocx_module_update()
endif()
