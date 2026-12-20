# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""ocx_toolchain and ocx_dependency_provider, and the CA switch of the tools commands.

The projects here are unedited: the CMakeLists.txt never includes the module, a preamble file in the source
directory does, and CMAKE_PROJECT_TOP_LEVEL_INCLUDES lists it. Case names are the names of the scratch suite
these were ported from (tests/PORT.md). Fixtures: surf (group toolchain: zig; group deps: binding Python3), surf_a
and surf_b (binding Foo, ninja then task) and lazy (lazy-mode in ocx.toml).
"""

import json
import re
import shutil
import sys

from harness import MACOS, WINDOWS, case, posix

HEAD = "cmake_minimum_required(VERSION 3.25)\nproject(t NONE)\n"
OUTSIDE = "was called outside the first project() call"
# The slim Python build keeps python.exe in a python/ directory on Windows and a bin/ directory elsewhere.
PY_EXE = "python/python.exe" if WINDOWS else "bin/python3"
PY_SUB = "/python" if WINDOWS else ""
SURF_TAIL = '"binaries":[],"entrypoints":[],"integrations":[],"advisories":[]'
# zig 0.15.2 cannot link against the macOS 26 SDK (undefined symbols such as _abort), so on macOS the compiler
# cases compile a static library: CMake's own compiler check then stops before the link, and the program is not run.
TRY_STATIC = ["-DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY"] if MACOS else []
HELLO_TARGET = "add_library(hello STATIC hello.c)\n" if MACOS else "add_executable(hello hello.c)\n"


def ninja(t):
    return t.pkg_id("basic", "ninja")


def served_re(t, group, binding, sub=""):
    """A prefix the module reports for a binding: the store path of the package, or on Windows (a junction that
    file(REAL_PATH) does not resolve on CMake 3.25 and 3.31) the project link."""
    store = f"{re.escape(str(t.ocx_home))}/packages/.*/content{sub}"
    if not WINDOWS:
        return store
    return f"({store}|{re.escape(t.links())}/{group}/{binding}/content{sub})"


def calls(t, pattern, want):
    """The logged ocx calls matching a regex."""
    t.expect(t.log_count(pattern) == want, f"expected {want} ocx call(s) matching {pattern!r}, got {t.log_count(pattern)}")


def cache(t):
    return (t.dir / "build" / "CMakeCache.txt").read_text(encoding="utf-8")


def cache_has(t, regex):
    t.expect(re.search(regex, cache(t), re.M) is not None, f"CMakeCache.txt lacks: {regex}")


def cache_lacks(t, regex):
    t.expect(re.search(regex, cache(t), re.M) is None, f"CMakeCache.txt has: {regex}")


def status_calls(t, want):
    calls(t, r" status( |$)", want)


def env_calls(t, want):
    calls(t, r" env( |$)", want)


def srcs(t):
    return t.dir / "src"


# --- an ocx tool before the languages ---------------------------------------------------------------


@case(needs="warm")
def surf_find_program(t):
    t.project_files("surf")
    t.plain(HEAD + 'find_program(MYPY NAMES python3 python NO_CACHE)\nmessage(STATUS "FOUND|${MYPY}")\n'
            'get_property(deps DIRECTORY PROPERTY CMAKE_CONFIGURE_DEPENDS)\nmessage(STATUS "DEPS|${deps}")\n')
    t.preamble("ocx_toolchain(GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_out(f"FOUND|{t.links()}/deps/Python3/content/{PY_EXE}")
    t.assert_out(f"DEPS|{t.src}/ocx.toml;{t.src}/ocx.lock")


@case()
def surf_find_program_system_without(t):
    t.plain(HEAD + 'find_program(MYPY NAMES python3 python NO_CACHE)\nmessage(STATUS "FOUND|${MYPY}")\n')
    t.conf()
    t.assert_ok()
    t.assert_no_out(".ocx/toolchain")


@case(needs="warm")
def surf_preset(t):
    t.project_files("surf")
    t.plain(HEAD + 'find_program(MYPY NAMES python3 python NO_CACHE)\nmessage(STATUS "FOUND|${MYPY}")\n')
    t.preamble("ocx_toolchain(GROUPS deps)\n")
    preset = {
        "version": 6,
        "configurePresets": [
            {
                "name": "p",
                "generator": "Ninja",
                "binaryDir": "${sourceDir}/build",
                "cacheVariables": {
                    "CMAKE_PROJECT_TOP_LEVEL_INCLUDES": "${sourceDir}/ocx_preamble.cmake",
                    "CMAKE_MAKE_PROGRAM": t.cfg.ninja,
                    "OCX_EXECUTABLE": t.ocx,
                },
            }
        ],
    }
    t.write("src/CMakePresets.json", json.dumps(preset, indent=1))
    t.norm_slashes = True
    t.rc, t.out = t._run([str(t.cfg.cmake), "--log-level=VERBOSE", "--preset", "p"], cwd=t.dir / "src")
    t.assert_ok()
    t.assert_out(f"FOUND|{t.links()}/deps/Python3/content/{PY_EXE}")


@case(needs="warm")
def surf_file_relative(t):
    (t.dir / "src" / "tools").mkdir(parents=True)
    for leaf in ("ocx.toml", "ocx.lock"):
        shutil.copy2(t.fixture_path("surf", leaf), t.dir / "src" / "tools" / leaf)
    t.plain(HEAD + 'find_program(MYPY NAMES python3 python NO_CACHE)\nmessage(STATUS "FOUND|${MYPY}")\n')
    t.preamble("ocx_toolchain(FILE tools GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_out(f"FOUND|{t.src}/tools/.ocx/toolchain/links/deps/Python3/content/{PY_EXE}")


# --- a compiler from the group --------------------------------------------------------------------------


def hello(t, generator):
    """Configures and builds a C program with zig from the toolchain group, and runs it."""
    t.project_files("surf")
    t.wrap(log=True)
    t.env["ZIG_GLOBAL_CACHE_DIR"] = t.p("zigcache")
    t.plain(HEAD.replace("NONE", "C").replace("project(t C)", "project(hello C)") + HELLO_TARGET)
    t.write("src/hello.c", '#include <stdio.h>\nint main(void) { puts("hello from the ocx compiler"); return 0; }\n')
    t.preamble("ocx_toolchain(GROUPS toolchain)\n")
    t.conf(t.top_level(), "-DCMAKE_C_COMPILER=zig", "-DCMAKE_C_COMPILER_ARG1=cc", *TRY_STATIC, generator=generator)
    t.assert_ok()
    cache_has(t, rf"^CMAKE_C_COMPILER:[A-Z]*={re.escape(t.links())}/toolchain/zig/content/zig(\.exe)?$")
    env_calls(t, 1)
    t.build()
    t.expect(t.brc == 0, f"build failed: {t.brc} {t.berr[-300:]}")
    run_hello(t, t.dir / "build")


def run_hello(t, directory):
    """The program is built and prints its line; on macOS only the static library is built (TRY_STATIC)."""
    if MACOS:
        t.expect((directory / "libhello.a").is_file(), "the library was not built")
        return
    exe = directory / ("hello.exe" if WINDOWS else "hello")
    t.expect(exe.is_file(), "the program was not built")
    if exe.is_file():
        t.rc, t.out = t._run([str(exe)])
        t.assert_ok()
        t.assert_out("hello from the ocx compiler")


@case(needs="warm+fake")
def surf_compiler_ninja(t):
    hello(t, "Ninja")


@case(needs="warm+fake", skip={"windows": "the platform has no make program on its PATH"})
def surf_compiler_makefiles(t):
    hello(t, "Unix Makefiles")


# The limit of a compiler named with -D in a preset: CMake rewrites the cached compiler to its resolved path, the preset
# passes the bare name again on the next configure, and CMake discards the cache before the include file has run.
@case(needs="warm")
def surf_compiler_twice(t):
    t.project_files("surf")
    t.env["ZIG_GLOBAL_CACHE_DIR"] = t.p("zigcache")
    t.plain("cmake_minimum_required(VERSION 3.25)\nproject(hello C)\n")
    t.preamble("ocx_toolchain(GROUPS toolchain)\n")
    args = [t.top_level(), "-DCMAKE_C_COMPILER=zig", "-DCMAKE_C_COMPILER_ARG1=cc", *TRY_STATIC]
    t.conf(*args)
    t.assert_ok()
    t.conf(*args, keep=True)
    t.assert_fail()
    t.assert_out("zig")
    t.conf("--fresh", *args, keep=True)
    t.assert_ok()


def preset_for(t, environment=None):
    t.write(
        "src/CMakePresets.json",
        json.dumps(
            {
                "version": 6,
                "configurePresets": [
                    {
                        "name": "p",
                        "generator": "Ninja",
                        "binaryDir": "${sourceDir}/build",
                        **({"environment": environment} if environment else {}),
                        "cacheVariables": {
                            **({"CMAKE_TRY_COMPILE_TARGET_TYPE": "STATIC_LIBRARY"} if MACOS else {}),
                            "CMAKE_PROJECT_TOP_LEVEL_INCLUDES": "${sourceDir}/ocx_preamble.cmake",
                            "CMAKE_MAKE_PROGRAM": t.cfg.ninja,
                            "OCX_EXECUTABLE": t.ocx,
                        },
                    }
                ],
            },
            indent=1,
        ),
    )


def preset_configure(t):
    t.norm_slashes = True
    t.rc, t.out = t._run([str(t.cfg.cmake), "--log-level=VERBOSE", "--preset", "p"], cwd=t.dir / "src")


# The compiler named through the preset's environment: a bare `CC` is looked up over the process PATH, not over
# CMAKE_PROGRAM_PATH, so it fails on every CMake of the matrix. (An absolute path in CC works, but it hard-codes the
# link layout of ocx, which is not an interface.)
@case(needs="warm")
def surf_compiler_env_bare_fails(t):
    t.project_files("surf")
    t.env["ZIG_GLOBAL_CACHE_DIR"] = t.p("zigcache")
    t.plain("cmake_minimum_required(VERSION 3.25)\nproject(hello C)\n")
    t.preamble("ocx_toolchain(GROUPS toolchain)\n")
    preset_for(t, {"CC": "zig cc"})
    preset_configure(t)
    t.assert_fail()
    t.assert_out("environment variable CC")
    t.assert_out("zig cc")


# The cache holds the resolved path (CMake rewrites it), so a second configure from the preset needs no --fresh.
# The path in CC hard-codes the link layout of ocx (.ocx/toolchain/links/<group>/<binding>/content), so the recipe is
# the preamble below.
@case(needs="warm")
def surf_compiler_env_absolute(t):
    t.project_files("surf")
    t.env["ZIG_GLOBAL_CACHE_DIR"] = t.p("zigcache")
    t.plain("cmake_minimum_required(VERSION 3.25)\nproject(hello C)\n")
    t.preamble("ocx_toolchain(GROUPS toolchain)\n")
    exe = "zig.exe" if WINDOWS else "zig"
    preset_for(t, {"CC": f"${{sourceDir}}/.ocx/toolchain/links/toolchain/zig/content/{exe} cc"})
    preset_configure(t)
    t.assert_ok()
    preset_configure(t)
    t.assert_ok()


# The recipe: the include file, which is the consumer's, names the compiler after ocx_toolchain. find_program searches
# CMAKE_PROGRAM_PATH, and a later configure passes no -D that could differ from the cache, so it needs no --fresh.
@case(needs="warm")
def surf_compiler_preamble_recipe(t):
    t.project_files("surf")
    t.env["ZIG_GLOBAL_CACHE_DIR"] = t.p("zigcache")
    t.plain("cmake_minimum_required(VERSION 3.25)\nproject(hello C)\n" + HELLO_TARGET)
    t.write("src/hello.c", '#include <stdio.h>\nint main(void) { puts("hello from the ocx compiler"); return 0; }\n')
    t.preamble(
        "ocx_toolchain(GROUPS toolchain)\nfind_program(ocx_zig NAMES zig NO_CACHE REQUIRED)\n"
        'set(CMAKE_C_COMPILER "${ocx_zig}")\nset(CMAKE_C_COMPILER_ARG1 cc)\n'
    )
    preset_for(t)
    preset_configure(t)
    t.assert_ok()
    preset_configure(t)  # no --fresh
    t.assert_ok()
    t.build(build="src/build")
    t.expect(t.brc == 0, f"build failed: {t.brc} {t.berr[-300:]}")
    run_hello(t, t.dir / "src" / "build")


# --- find_package served from a binding -----------------------------------------------------------------


def surf_python3(t, arguments):
    t.project_files("surf")
    t.wrap(log=True)
    t.plain(HEAD + f'find_package(Python3 {arguments})\nmessage(STATUS "PY|${{Python3_FOUND}}|${{Python3_EXECUTABLE}}")\n')
    t.preamble("ocx_dependency_provider(GROUPS deps)\n")


@case(needs="warm+fake")
def surf_provider_python3(t):
    surf_python3(t, "3.8 REQUIRED COMPONENTS Interpreter")
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_out("is served from the binding Python3")
    t.assert_match(f"PY\\|TRUE\\|{served_re(t, 'deps', 'Python3', PY_SUB)}/")
    t.assert_out("Found Python3:")
    status_calls(t, 1)
    env_calls(t, 1)
    t.expect(f"--format json --project {t.src}/ocx.toml env -g deps" in t.log_lines(), "the env call is not the plain one")
    cache_has(t, rf"^Python3_ROOT:PATH={served_re(t, 'deps', 'Python3', PY_SUB)}$")


# The same join without a fake ocx, so it runs on Windows: the zig binding of another group shares the
# report, and none of its rows may reach Python3_ROOT (a single prefix, no ';').
@case(needs="warm")
def surf_provider_digest_join_real(t):
    t.project_files("surf")
    t.plain(HEAD + "find_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)\n")
    t.preamble("ocx_dependency_provider(GROUPS toolchain deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    cache_has(t, rf"^Python3_ROOT:PATH={served_re(t, 'deps', 'Python3', PY_SUB)}$")
    cache_has(t, r"^Python3_ROOT:PATH=[^;]*$")


@case(needs="warm+fake")
def surf_provider_quiet(t):
    surf_python3(t, "3.8 QUIET COMPONENTS Interpreter")
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_match(f"PY\\|TRUE\\|{served_re(t, 'deps', 'Python3', PY_SUB)}/")
    t.assert_no_out("Found Python3:")


@case(needs="warm+fake")
def surf_provider_version_quiet(t):
    surf_python3(t, "99.0 QUIET COMPONENTS Interpreter")
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_out("is served from the binding Python3")
    t.assert_out("PY|FALSE|")
    t.assert_no_out("Could NOT find")


@case(needs="warm+fake")
def surf_provider_version_required(t):
    surf_python3(t, "99.0 REQUIRED COMPONENTS Interpreter")
    t.conf(t.top_level())
    t.assert_fail()
    t.assert_out("is served from the binding Python3")
    t.assert_out("Could NOT find Python3")


@case(needs="fake")
def surf_provider_falls_through(t):
    t.project_files("surf")
    t.wrap(log=True)
    t.plain(HEAD + 'find_package(Nope QUIET)\nmessage(STATUS "NOPE|${Nope_FOUND}")\n')
    t.preamble("ocx_dependency_provider(GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_no_out("is served from")
    status_calls(t, 1)
    env_calls(t, 0)
    cache_lacks(t, r"^Nope_ROOT")


@case(needs="fake")
def surf_provider_case_sensitive(t):
    t.project_files("surf")
    t.wrap(log=True)
    t.plain(HEAD + 'find_package(python3 QUIET)\nmessage(STATUS "PY|${python3_FOUND}")\n')
    t.preamble("ocx_dependency_provider(GROUPS deps)\n")
    t.conf(t.top_level())
    if not (MACOS or WINDOWS):  # a case-insensitive file system finds CMake's own FindPython3 for `python3`
        t.assert_ok()
        t.assert_out("PY|0")
    t.assert_no_out("is served from")
    env_calls(t, 0)
    cache_lacks(t, r"^python3_ROOT")
    cache_lacks(t, r"^Python3_ROOT")


@case(needs="fake")
def surf_provider_other_group(t):
    t.project_files("surf")
    t.wrap(log=True)
    t.plain(HEAD + "find_package(zig QUIET)\n")
    t.preamble("ocx_dependency_provider(GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_no_out("is served from")
    env_calls(t, 0)


# <X>_DIR is dropped when the package behind a binding changes, though the project link keeps its path:
# ninja, then ninja again, then task, all under the binding name Foo.
@case(needs="warm")
def surf_provider_dir_dropped(t):
    t.project_files("surf_a")
    t.plain(HEAD + "find_package(Foo QUIET)\n")
    t.preamble(
        "ocx_dependency_provider(GROUPS default)\nmacro(my_provider method name)\n  ocx_provide_dependency(my_served \"${method}\" \"${name}\")\n"
        '  message(STATUS "DIR|${Foo_DIR}|")\n  if(my_served)\n    find_package("${name}" ${ARGN} BYPASS_PROVIDER)\n  endif()\n  unset(my_served)\nendmacro()\n'
        "cmake_language(SET_DEPENDENCY_PROVIDER my_provider SUPPORTED_METHODS FIND_PACKAGE)\n"
    )
    t.conf(t.top_level(), "-DFoo_DIR=/seeded-one")
    t.assert_ok()
    t.assert_out("DIR||")
    cache_has(t, rf"^Foo_ROOT:PATH={served_re(t, 'default', 'Foo')}$")
    first = re.search(r"(?m)^Foo_ROOT.*$", cache(t)).group(0)
    t.conf(t.top_level(), "-DFoo_DIR=/seeded-two", keep=True)
    t.assert_ok()
    t.assert_out("DIR|/seeded-two|")
    for leaf in ("ocx.toml", "ocx.lock"):
        shutil.copy2(t.fixture_path("surf_b", leaf), t.dir / "src" / leaf)
    t.conf(t.top_level(), "-DFoo_DIR=/seeded-three", keep=True)
    t.assert_ok()
    t.assert_out("DIR||")
    if not WINDOWS:  # a Windows link keeps its path where file(REAL_PATH) does not resolve it; the digests drop Foo_DIR
        t.expect(re.search(r"(?m)^Foo_ROOT.*$", cache(t)).group(0) != first, "Foo_ROOT did not follow the package")


# --- one env call for both commands ------------------------------------------------------------------------


@case(needs="warm+fake")
def surf_both_share_env(t):
    t.project_files("surf")
    t.wrap(log=True)
    t.plain(HEAD + 'find_program(MYPY NAMES python3 python NO_CACHE)\nfind_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)\n'
            'find_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)\nmessage(STATUS "FOUND|${MYPY}|${Python3_EXECUTABLE}")\n')
    t.preamble("ocx_toolchain(GROUPS deps)\nocx_dependency_provider(GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_match(f"FOUND\\|{re.escape(t.links())}/deps/Python3/content/{PY_EXE}\\|{served_re(t, 'deps', 'Python3', PY_SUB)}/")
    status_calls(t, 1)
    env_calls(t, 1)


@case(needs="warm+fake")
def surf_policy_change_splits_env(t):
    # a call that ran under ALLOW_UNVERIFIED is not served to a command after the policy is withdrawn
    t.project_files("surf")
    t.wrap(log=True)
    t.plain(HEAD + "find_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)\n")
    t.preamble("ocx_policy(ALLOW_UNVERIFIED)\nocx_toolchain(GROUPS deps)\nocx_policy()\nocx_dependency_provider(GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    env_calls(t, 2)


@case(needs="warm+fake")
def surf_both_other_groups(t):
    t.project_files("surf")
    t.wrap(log=True)
    t.plain(HEAD + "find_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)\n")
    t.preamble("ocx_toolchain(GROUPS toolchain)\nocx_dependency_provider(GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    status_calls(t, 1)
    env_calls(t, 2)


# --- a provider of the consumer's own chains to this one ---------------------------------------------------


@case(needs="warm+fake")
def surf_provider_chain(t):
    t.project_files("surf")
    t.wrap(log=True)
    t.plain(HEAD + 'find_package(Special QUIET)\nfind_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)\nfind_package(Nope QUIET)\n'
            'message(STATUS "CHAIN|${Nope_FOUND}|${Python3_EXECUTABLE}")\n')
    t.preamble(
        'ocx_dependency_provider(GROUPS deps)\nmacro(my_provider method name)\n  if("${name}" STREQUAL "Special")\n    message(STATUS "MINE|${name}")\n  else()\n'
        '    ocx_provide_dependency(my_served "${method}" "${name}")\n    if(my_served)\n      find_package("${name}" ${ARGN} BYPASS_PROVIDER)\n    endif()\n'
        "    unset(my_served)\n  endif()\nendmacro()\ncmake_language(SET_DEPENDENCY_PROVIDER my_provider SUPPORTED_METHODS FIND_PACKAGE)\n"
    )
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_out("MINE|Special")
    t.assert_match(f"CHAIN\\|[^|]*\\|{served_re(t, 'deps', 'Python3', PY_SUB)}/")
    env_calls(t, 1)


@case()
def surf_provide_without_provider(t):
    t.plain(HEAD)
    t.preamble("ocx_provide_dependency(served FIND_PACKAGE Python3)\n")
    t.conf(t.top_level())
    t.assert_refused("call ocx_dependency_provider(GROUPS <group>...) first")


def fake_env(t, report):
    """`env` prints that file and is logged; every other call is the canary's."""
    t.wrap(log=True, on=[("* env*", t.answer(out_file=report))])


def fake_report(t, items, tail=SURF_TAIL):
    return t.write("report.json", '{"schema_version":2,"items":[%s],%s}' % (",\n".join(items), tail))


@case(needs="fake")
def surf_provider_missing_rows(t):
    t.project_files("surf")
    fake_env(t, fake_report(t, []))
    t.plain(HEAD + "find_package(Python3 QUIET COMPONENTS Interpreter)\n")
    t.preamble("ocx_dependency_provider(GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_refused("find_package(Python3): ocx reported no PATH or CMAKE_PREFIX_PATH row for the binding Python3")
    t.assert_out("Fix: give the package of Python3 such a row")


# The rows of a binding are those whose package digest is one of its platform digests: a prefix row of
# Python3's digest is taken as given, a PATH row of another digest and a row with no package are ignored.
@case(needs="fake")
def surf_provider_digest_join(t):
    t.project_files("surf")
    for name in ("pfx", "other/bin", "shim"):
        (t.dir / name).mkdir(parents=True)
    d = t.p
    fake_env(
        t,
        fake_report(
            t,
            [
                f'{{"key":"PATH","value":"{d("shim")}","kind":"path"}}',
                f'{{"key":"PATH","value":"{d("other/bin")}","kind":"path","package":"{ninja(t)}"}}',
                f'{{"key":"CMAKE_PREFIX_PATH","value":"{d("pfx")}","kind":"path","package":"{t.pkg_id("surf", "Python3")}"}}',
            ],
        ),
    )
    t.plain(HEAD + "find_package(Python3 QUIET)\n")
    t.preamble("ocx_dependency_provider(GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    cache_has(t, rf"^Python3_ROOT:PATH={re.escape(d('pfx'))}$")


# --- where the commands may be called ----------------------------------------------------------------------


def where(t, command, place, text):
    t.project_files("surf")
    include = f'include("{t.module}")\n'
    if place == "after_project":
        t.plain(HEAD + include + f"{command}(GROUPS deps)\n")
        t.conf()
    elif place == "before_project":
        t.plain("cmake_minimum_required(VERSION 3.25)\n" + include + f"{command}(GROUPS deps)\nproject(t NONE)\n")
        t.conf()
    elif place == "subdirectory":
        t.write("src/sub/CMakeLists.txt", include + f"{command}(GROUPS deps)\n")
        t.plain(HEAD + "add_subdirectory(sub)\n")
        t.conf()
    elif place == "second_call":
        t.plain(HEAD)
        t.preamble(f"{command}(GROUPS deps)\n{command}(GROUPS deps)\n")
        t.conf(t.top_level())
    else:
        script = t.write("script.cmake", include + f"{command}(GROUPS deps)\n")
        t.run_script(script)
    t.assert_refused(text)


for command, short in (("ocx_toolchain", "toolchain"), ("ocx_dependency_provider", "provider")):
    for place, text in (
        ("after_project", OUTSIDE),
        ("before_project", OUTSIDE),
        ("subdirectory", OUTSIDE),
        ("second_call", f"{command}() was already called in this configure"),
        ("script", f"{command}() needs a project, it has no meaning under cmake -P"),
    ):

        def make(command=command, place=place, text=text):
            def body(t):
                where(t, command, place, text)
                if place == "after_project":
                    t.assert_out("CMAKE_PROJECT_TOP_LEVEL_INCLUDES")

            return body

        case(name=f"surf_{short}_{place}")(make())


@case()
def surf_groups_required(t):
    t.project_files("surf")
    t.plain(HEAD)
    t.preamble("ocx_toolchain()\n")
    t.conf(t.top_level())
    t.assert_refused("ocx_toolchain: GROUPS is missing")
    t.preamble('ocx_dependency_provider(FILE "${CMAKE_SOURCE_DIR}" LAZY_MODE never)\n')
    t.conf(t.top_level())
    t.assert_refused("ocx_dependency_provider: GROUPS is missing")


# --- refusals before project() enables a language -------------------------------------------------------------


def surf_status(t, command, kind):
    t.project_files("surf")
    t.plain("cmake_minimum_required(VERSION 3.25)\nproject(t C)\n")
    groups = "deps"
    if kind == "stale":
        with open(t.dir / "src" / "ocx.toml", "a", encoding="utf-8", newline="\n") as handle:
            handle.write('\n[group.more.tools]\nninja2 = "ocx.sh/ninja-build/ninja:1.12"\n')
    elif kind == "missing":
        (t.dir / "src" / "ocx.lock").unlink()
    else:
        groups = "nope"
    t.preamble(f"{command}(GROUPS {groups})\n")
    before = t.tree_listing(t.src)
    t.conf(t.top_level())
    if kind == "stale":
        t.assert_refused("is stale")
        t.assert_out(f"Fix: run: ocx --project {t.src} lock")
    elif kind == "missing":
        t.assert_refused("has no usable ocx.lock")
        t.assert_out(f"Fix: run: ocx --project {t.src} lock")
    else:
        t.assert_refused(f"group 'nope' is not in {t.src}/ocx.toml; the known groups are: default, deps, toolchain")
    t.assert_no_out("compiler identification")
    t.expect(t.tree_listing(t.src) == before, "the source directory changed")


for command, short in (("ocx_toolchain", "toolchain"), ("ocx_dependency_provider", "provider")):
    for kind, label in (("stale", "stale"), ("missing", "missing_lock"), ("group", "unknown_group")):

        def make(command=command, kind=kind):
            return lambda t: surf_status(t, command, kind)

        case(name=f"surf_{short}_{label}")(make())


# --- a lazy choice -----------------------------------------------------------------------------------------------


@case(needs="cold")
def surf_toolchain_lazy_refused(t):
    t.ocx_home = t.p("cold")
    t.project_files("lazy")
    t.plain(HEAD)
    t.preamble("ocx_toolchain(GROUPS default)\n")
    t.conf(t.top_level())
    t.assert_refused("ocx_toolchain: the package is deferred")
    t.assert_out("Fix: pass LAZY_MODE never on this call")
    t.assert_no_out("FOUND")


@case(needs="cold+fake")
def surf_provider_lazy_refused(t):
    t.ocx_home = t.p("cold")
    t.project_files("surf")
    t.wrap(log=True)
    t.plain(HEAD + "find_package(Python3 REQUIRED COMPONENTS Interpreter)\n")
    t.preamble("ocx_dependency_provider(GROUPS deps LAZY_MODE always)\n")
    t.conf(t.top_level())
    t.assert_refused("find_package(Python3): the package is deferred")
    t.assert_out("Fix: pass LAZY_MODE never on this call")
    t.expect(f"--format json --project {t.src}/ocx.toml env -g deps --lazy-mode always" in t.log_lines(), "the lazy flag was not passed through")
    t.expect(t.packages_in(t.ocx_home) == 0, "a lazy call installed a package")


@case(needs="warm+fake")
def surf_toolchain_lazy_never(t):
    t.project_files("lazy")
    t.wrap(log=True)
    t.plain(HEAD + 'find_program(NINJA NAMES ninja NO_CACHE)\nmessage(STATUS "FOUND|${NINJA}")\n')
    t.preamble("ocx_toolchain(GROUPS default LAZY_MODE never)\n")
    t.conf(t.top_level())
    t.assert_ok()
    t.expect(re.search(rf"FOUND\|{re.escape(t.links())}/default/ninja/content/ninja(\.exe)?( |$)", t.flat) is not None, "ninja is not the project link")
    t.expect(f"--format json --project {t.src}/ocx.toml env -g default --lazy-mode never" in t.log_lines(), "the lazy flag was not passed through")


# --- the module writes no cache entry of its own -----------------------------------------------------------------------


@case(needs="warm")
def surf_cache_clean(t):
    t.project_files("surf")
    t.plain(HEAD + 'message(STATUS "PG|${CMAKE_PROGRAM_PATH}")\nmessage(STATUS "PP|${CMAKE_PREFIX_PATH}")\n')
    t.preamble("ocx_toolchain(GROUPS toolchain deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    cache_lacks(t, r"^CMAKE_PROGRAM_PATH")
    cache_lacks(t, r"^CMAKE_PREFIX_PATH")
    links = t.links()
    t.assert_out(f"PG|{links}/toolchain/zig/content;{links}/deps/Python3/content{'/python' if WINDOWS else '/bin'}")
    t.assert_out(f"PP|{links}/toolchain/zig/content;{links}/deps/Python3/content{PY_SUB}")


@case(needs="warm")
def surf_caller_entries_kept(t):
    t.project_files("surf")
    t.plain(HEAD + 'message(STATUS "PG|${CMAKE_PROGRAM_PATH}")\nmessage(STATUS "PP|${CMAKE_PREFIX_PATH}")\n')
    t.preamble("ocx_toolchain(GROUPS deps)\n")
    t.conf(t.top_level(), "-DCMAKE_PROGRAM_PATH=/caller/bin", "-DCMAKE_PREFIX_PATH=/caller/one;/caller/two")
    t.assert_ok()
    links = t.links()
    t.assert_out(f"PG|{links}/deps/Python3/content{'/python' if WINDOWS else '/bin'};/caller/bin")
    t.assert_out(f"PP|{links}/deps/Python3/content{PY_SUB};/caller/one;/caller/two")
    cache_has(t, r"^CMAKE_PROGRAM_PATH:[A-Z]*=/caller/bin$")
    cache_has(t, r"^CMAKE_PREFIX_PATH:[A-Z]*=/caller/one;/caller/two$")
    cache_lacks(t, r"\.ocx/toolchain.*(CMAKE_PROGRAM_PATH|CMAKE_PREFIX_PATH)|(CMAKE_PROGRAM_PATH|CMAKE_PREFIX_PATH).*\.ocx/toolchain")


# --- the CA bundle: ocx refuses a bundle over its size cap with exit 74 ----------------------------------------------------


def big_ca(t):
    """A PEM file over the 32 KiB cap of ocx, made of the fixture's certificate."""
    pem = (t.dir / "srv" / "cert.pem").read_text(encoding="ascii")
    big = t.dir / "big.pem"
    big.write_text(pem * (40000 // len(pem) + 2), encoding="ascii", newline="\n")
    t.expect(big.stat().st_size > 40000, "the test bundle is too small to cross the cap")
    t.env["CA"] = posix(big)


@case(server=True)
def ca_cap_refused(t):
    t.fixture("basic")
    big_ca(t)
    t.mk('set_property(GLOBAL PROPERTY __OCX_EXTRA_CA_CERTS "$ENV{CA}")\nocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("ocx status exited 74 (extra_ca_unreadable)")
    t.assert_out("Fix: ocx cannot read the CA bundle in OCX_EXTRA_CA_CERTS")
    t.assert_out("-DOCX_EXTRA_CA_CERTS= (defined and empty)")
    t.conf("-DOCX_EXTRA_CA_CERTS=")
    t.assert_ok()


@case(server=True)
def ca_cap_refused_toolchain(t):
    big_ca(t)
    t.project_files("surf")
    t.plain(HEAD)
    t.preamble('set_property(GLOBAL PROPERTY __OCX_EXTRA_CA_CERTS "$ENV{CA}")\nocx_toolchain(GROUPS deps)\n')
    t.conf(t.top_level())
    t.assert_refused("ocx status exited 74 (extra_ca_unreadable)")
    t.assert_out("-DOCX_EXTRA_CA_CERTS= (defined and empty)")
    t.conf(t.top_level(), "-DOCX_EXTRA_CA_CERTS=")
    t.assert_ok()


@case(server=True)
def ca_empty_variable_forwards_nothing(t):
    t.fixture("basic")
    t.env["CA"] = t.fx.ca
    t.mk('set_property(GLOBAL PROPERTY __OCX_EXTRA_CA_CERTS "$ENV{CA}")\nocx_project(dev FILE "${PROJ}")\nshow(dev)\n')
    t.conf()
    t.assert_ok()
    t.assert_out(f"E:dev|OCX_EXTRA_CA_CERTS={t.fx.ca}")
    t.conf("-DOCX_EXTRA_CA_CERTS=")
    t.assert_ok()
    t.assert_no_out("OCX_EXTRA_CA_CERTS")
    own = t.dir / "own.pem"
    shutil.copy2(t.fx.ca, own)
    t.conf(f"-DOCX_EXTRA_CA_CERTS={posix(own)}")
    t.assert_ok()
    t.assert_out(f"E:dev|OCX_EXTRA_CA_CERTS={posix(own)}")
    t.assert_no_out(t.fx.ca)


# --- review findings -------------------------------------------------------------------------------------------------------


# try_compile: the include runs once without the platform-variable listing, and is refused with its cause inside one.
@case(needs="warm")
def surf_try_compile(t):
    t.project_files("surf")
    # A Windows runner has no C compiler on the scrubbed PATH: the zig of the toolchain group compiles there.
    if WINDOWS:
        t.env["ZIG_GLOBAL_CACHE_DIR"] = t.p("zigcache")
        groups, compiler = "toolchain deps", ["-DCMAKE_C_COMPILER=zig", "-DCMAKE_C_COMPILER_ARG1=cc"]
    else:
        cc = shutil.which("cc") or shutil.which("gcc") or shutil.which("clang")
        if not cc:
            t.check("no C compiler on this machine")
            return
        groups, compiler = "deps", [f"-DCMAKE_C_COMPILER={posix(cc)}"]
    t.write("src/x.c", "int main(void){return 0;}\n")
    t.plain(
        "cmake_minimum_required(VERSION 3.25)\nproject(t C)\ninclude(CheckCSourceCompiles)\n"
        'check_c_source_compiles("int main(void){return 0;}" HAVE_MAIN)\n'
        'try_compile(R "${CMAKE_BINARY_DIR}/tc" SOURCES "${CMAKE_SOURCE_DIR}/x.c")\nmessage(STATUS "TC|${HAVE_MAIN}|${R}")\n'
    )
    t.preamble(f'message(STATUS "PREAMBLE ran")\nocx_toolchain(GROUPS {groups})\n')
    t.conf(t.top_level(), *compiler)
    t.assert_ok()
    t.assert_out("TC|1|TRUE")
    t.expect(t.count("PREAMBLE ran") == 1, "the preamble did not run exactly once")
    t.plain(
        "cmake_minimum_required(VERSION 3.25)\nset(CMAKE_TRY_COMPILE_PLATFORM_VARIABLES CMAKE_PROJECT_TOP_LEVEL_INCLUDES OCX_EXECUTABLE)\nproject(t C)\n"
    )
    t.conf(t.top_level(), *compiler)
    t.assert_refused("ocx_toolchain() ran inside a try_compile project")
    t.assert_out("remove CMAKE_PROJECT_TOP_LEVEL_INCLUDES from CMAKE_TRY_COMPILE_PLATFORM_VARIABLES")


# The caller's -D<Binding>_ROOT loses to the binding (documented).
@case(needs="warm+fake")
def surf_provider_overrides_root(t):
    surf_python3(t, "3.8 REQUIRED COMPONENTS Interpreter")
    t.conf(t.top_level(), "-DPython3_ROOT=/my/own")
    t.assert_ok()
    cache_has(t, rf"^Python3_ROOT:PATH={served_re(t, 'deps', 'Python3', PY_SUB)}$")
    cache_lacks(t, "/my/own")


# Neither command touches the environment of the configure.
@case(needs="warm")
def surf_env_untouched(t):
    t.project_files("surf")
    t.plain(HEAD + 'find_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)\n'
            'message(STATUS "ENV|$ENV{PATH}|$ENV{CMAKE_PREFIX_PATH}|$ENV{CMAKE_PROGRAM_PATH}|")\n')
    t.preamble("ocx_toolchain(GROUPS deps)\nocx_dependency_provider(GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_out("ENV|" + t.environment()["PATH"].replace("\\", "/") + "|||")


# A method other than FIND_PACKAGE is not served, even for a binding name.
@case()
def surf_provide_other_method(t):
    t.project_files("surf")
    t.plain(HEAD)
    t.preamble(
        "ocx_dependency_provider(GROUPS deps)\nocx_provide_dependency(served FETCHCONTENT_MAKEAVAILABLE_SERIAL Python3)\n"
        'message(STATUS "SERVED|${served}|")\nocx_provide_dependency(served FIND_PACKAGE Python3)\nmessage(STATUS "SERVED|${served}|")\n'
    )
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_out("SERVED|FALSE|")
    t.assert_out("SERVED|TRUE|")
    t.expect(t.count("SERVED|FALSE|") == 1, "the other method was served")


@case()
def surf_semicolon_refused(t):
    t.project_files("surf")
    t.plain(HEAD)
    t.preamble('ocx_toolchain(GROUPS "toolchain;deps")\n')
    t.conf(t.top_level())
    t.assert_refused("ocx_toolchain: argument 1 contains a semicolon")
    t.preamble('ocx_dependency_provider(GROUPS "toolchain;deps")\n')
    t.conf(t.top_level())
    t.assert_refused("ocx_dependency_provider: argument 1 contains a semicolon")


@case()
def surf_removed_name(t):
    t.project_files("surf")
    t.plain(HEAD)
    for body in ("ocx_toolchain(GROUPS deps)\n", "ocx_dependency_provider(GROUPS deps)\n"):
        t.preamble(body)
        t.conf(t.top_level(), "-DOCX_REFRESH=ON")
        t.assert_refused("OCX_REFRESH was removed")


# One prefix reached by a PATH row and a prefix row, and by two links to one directory, is listed once.
@case(needs="warm+fake")
def surf_prefix_deduplicated(t):
    t.project_files("surf")
    (t.dir / "pfx" / "bin").mkdir(parents=True)
    (t.dir / "link").symlink_to(t.dir / "pfx")
    pkg = t.pkg_id("surf", "Python3")
    d = t.p
    fake_env(
        t,
        fake_report(
            t,
            [
                f'{{"key":"PATH","value":"{d("pfx")}/bin","kind":"path","package":"{pkg}"}}',
                f'{{"key":"CMAKE_PREFIX_PATH","value":"{d("pfx")}","kind":"path","package":"{pkg}"}}',
                f'{{"key":"CMAKE_PREFIX_PATH","value":"{d("link")}","kind":"path","package":"{pkg}"}}',
            ],
        ),
    )
    t.plain(HEAD + 'message(STATUS "PP|${CMAKE_PREFIX_PATH}|")\nfind_package(Python3 QUIET)\n')
    t.preamble("ocx_toolchain(GROUPS deps)\nocx_dependency_provider(GROUPS deps)\n")
    t.conf(t.top_level())
    t.assert_ok()
    t.assert_out(f"PP|{d('pfx')};{d('link')}|")
    # CMake before 4.4 does not resolve a Windows link in file(REAL_PATH): both rows stay (the documented limit).
    major_minor = tuple(int(part) for part in t.cfg.cmake_version.split(".")[:2])
    root = f"{d('pfx')};{d('link')}" if WINDOWS and major_minor < (4, 4) else d("pfx")
    cache_has(t, rf"^Python3_ROOT:PATH={re.escape(root)}$")


# --- no read of an unset variable ---------------------------------------------------------------------------------------
# A project that gates on --warn-uninitialized must be able to use the module (CMK-CORE-03). CMake reports only
# the files below the source or binary directory, so the module is vendored into the project. The flag runs with
# the dev error switched off: the project's own reads cannot fail the configure, and only the module's are counted.


def vendor(t):
    (t.dir / "src" / "cmake").mkdir(parents=True, exist_ok=True)
    shutil.copy2(t.module, t.dir / "src" / "cmake" / "ocx.cmake")


def assert_no_module_uninitialized(t):
    chunks = re.split(r"(?=CMake (?:Deprecation )?(?:Warning|Error))", t.out)[1:]
    for chunk in chunks:
        flat = re.sub(r"\s+", " ", chunk)
        t.expect("uninitialized variable" not in flat or "ocx.cmake" not in flat, f"the module reads an unset variable: {flat[:240]}")


@case(needs="warm")
def uninitialized_core_commands(t):
    t.fixture("basic")
    t.env["ID"] = ninja(t)
    t.link_ocx("bin")
    vendor(t)
    t.allowed_warnings.append("uninitialized variable")
    t.plain(
        HEAD + 'include("${CMAKE_CURRENT_LIST_DIR}/cmake/ocx.cmake")\nocx_bootstrap()\nocx_policy(ALLOW_YANKED)\n'
        'ocx_project(dev FILE "${PROJ}" TARGETS)\nocx_package(Foo PACKAGES "$ENV{ID}" ROOT TARGETS)\nfind_package(Foo QUIET)\n'
    )
    # an empty variable reaches the default cache root, which reads XDG_CACHE_HOME; an empty environment value warns on Windows
    t.conf("-UOCX_EXECUTABLE", "-DOCX_BOOTSTRAP_CACHE=", "--warn-uninitialized", "-Wno-error=dev")
    t.assert_ok()
    t.assert_out("(path)")
    assert_no_module_uninitialized(t)


@case(needs="warm")
def uninitialized_provider_and_toolchain(t):
    t.project_files("surf")
    vendor(t)
    t.allowed_warnings.append("uninitialized variable")
    t.plain(HEAD + "find_package(Python3 3.8 REQUIRED COMPONENTS Interpreter)\n")
    t.write("src/ocx_preamble.cmake", 'include("${CMAKE_CURRENT_LIST_DIR}/cmake/ocx.cmake")\nocx_toolchain(GROUPS deps)\nocx_dependency_provider(GROUPS deps)\n')
    t.conf(t.top_level(), "--warn-uninitialized", "-Wno-error=dev")
    t.assert_ok()
    assert_no_module_uninitialized(t)


@case()
def surf_no_ocx_names_the_include_file(t):
    # the include-file route has no CMakeLists.txt to edit: the fix names the include file
    t.project_files("surf")
    t.path = []
    t.plain(HEAD)
    t.preamble("ocx_toolchain(GROUPS deps)\n")
    t.conf(t.top_level(), "-UOCX_EXECUTABLE")
    t.assert_refused("no usable ocx found, nothing on PATH or in the cache")
    t.assert_out("or call ocx_bootstrap() in the include file before ocx_toolchain or ocx_dependency_provider")
    t.assert_no_out("add ocx_bootstrap() to the project")
