# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""ocx_project, ocx_package, ocx_policy, ocx_get_exec and the exec and target forms.

Case names are the names of the scratch suite these were ported from (tests/PORT.md). The packages come
from the live registry through the warm store (`needs="warm"`, one per CTest run) or, where first use is
the subject, a cold store of the case (`needs="cold"`). A package is named by `t.pkg_id(fixture, binding)`:
the declared name and the digest the lock of the fixture holds for this host.
"""

import re
import shutil
import time
from pathlib import Path

from harness import HERE, MACOS, WINDOWS, Skip, case, posix

FIXTURES = HERE / "fixtures" / "projects"

LOCK_BLOCK = '\n[group.more.tools]\nninja2 = "ocx.sh/ninja-build/ninja:1.12"\n'
EXE = r"(\.exe)?"
SUFFIX = ".exe" if WINDOWS else ""  # the stand-in for a tool is an executable


def ninja(t):
    return t.pkg_id("basic", "ninja")


def task(t):
    return t.pkg_id("basic", "task")


def stale(t):
    """Appends a group to ocx.toml: the lock beside it is no longer current."""
    with open(t.dir / "proj" / "ocx.toml", "a", encoding="utf-8", newline="\n") as handle:
        handle.write(LOCK_BLOCK)


def unchanged(t, before):
    t.expect(t.tree_listing(t.prj) == before, "the project directory changed")


def packages(home):
    """Package directories (registry/sha256/xx/rest) of a store."""
    return sorted(str(p) for p in Path(home, "packages").glob("*/*/*/*") if p.is_dir())


# --- the exact prefix ---------------------------------------------------------------------------


@case()
def prefix_default(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}")\nshow(dev)\n')
    t.conf()
    t.assert_ok()
    t.assert_elems("dev", [*t.head_elems(), "--project", f"{t.prj}/ocx.toml", "exec", "--"])


@case()
def prefix_override(t):
    t.fixture("basic")
    t.mk('set(OCX_NO_CONSENT 0)\nset(OCX_NO_UPDATE_CHECK "")\nset(OCX_SELF_UPDATE notify)\nocx_project(dev FILE "${PROJ}")\nshow(dev)\n')
    t.conf()
    t.assert_ok()
    t.assert_elems(
        "dev",
        [
            t.cmd_of(), "-E", "env", f"OCX_BINARY_PIN={t.ocx}", "OCX_NO_PROJECT=1", "OCX_NO_CONSENT=0", "OCX_SELF_UPDATE=notify",
            "OCX_NO_CONFIG_REFRESH=1", "--unset=OCX_NO_VERIFY", "--unset=OCX_ALLOW_YANKED", "--", t.ocx, "--project", f"{t.prj}/ocx.toml", "exec", "--",
        ],
    )


@case(server=True)
def prefix_ca(t):
    # one real certificate: ocx reads the bundle on every call
    t.fixture("basic")
    t.env["CA"] = t.fx.ca
    t.mk('set_property(GLOBAL PROPERTY __OCX_EXTRA_CA_CERTS "$ENV{CA}")\nocx_project(dev FILE "${PROJ}")\nshow(dev)\n')
    t.conf()
    t.assert_ok()
    t.assert_elems(
        "dev",
        [
            t.cmd_of(), "-E", "env", f"OCX_BINARY_PIN={t.ocx}", "OCX_NO_PROJECT=1", "OCX_NO_CONSENT=1", "OCX_NO_UPDATE_CHECK=1",
            "OCX_SELF_UPDATE=manual", "OCX_NO_CONFIG_REFRESH=1", f"OCX_EXTRA_CA_CERTS={t.fx.ca}", "--unset=OCX_NO_VERIFY",
            "--unset=OCX_ALLOW_YANKED", "--", t.ocx, "--project", f"{t.prj}/ocx.toml", "exec", "--",
        ],
    )


@case()
def prefix_options(t):
    t.fixture("basic")
    t.mk(
        "set(OCX_ARGS --offline --index /some/index)\n"
        'ocx_project(dev FILE "${PROJ}" GROUPS default extra EXEC_OPTIONS --clean --env K=V LAZY_MODE always)\nshow(dev)\n'
    )
    t.conf()
    t.assert_ok()
    t.assert_elems(
        "dev",
        [
            *t.head_elems(), "--offline", "--index", "/some/index", "--project", f"{t.prj}/ocx.toml", "exec", "-g", "default", "-g", "extra",
            "--lazy-mode", "always", "--clean", "--env", "K=V", "--",
        ],
    )


@case()
def prefix_ocx_args_environment(t):
    t.fixture("basic")
    t.env["OCX_ARGS"] = "--offline;--frozen"
    t.mk('ocx_project(dev FILE "${PROJ}")\nshow(dev)\n')
    t.conf()
    t.assert_ok()
    t.assert_elems("dev", [*t.head_elems(), "--offline", "--frozen", "--project", f"{t.prj}/ocx.toml", "exec", "--"])


@case()
def prefix_package(t):
    t.env.update(ID1=ninja(t), ID2=task(t))
    t.mk('set(OCX_ARGS --frozen)\nocx_package(tools PACKAGES "$ENV{ID1}" "$ENV{ID2}" EXEC_OPTIONS --clean LAZY_MODE never)\nshow(tools)\n')
    t.conf()
    t.assert_ok()
    t.assert_elems("tools", [*t.head_elems(package=True), "--frozen", "package", "exec", "--lazy-mode", "never", "--clean", ninja(t), task(t), "--"])


@case()
def prefix_policy(t):
    t.fixture("basic")
    t.mk(
        'ocx_policy(ALLOW_UNVERIFIED)\nocx_project(a FILE "${PROJ}")\nocx_policy(ALLOW_YANKED ALLOW_UNVERIFIED)\n'
        'ocx_project(b FILE "${PROJ}")\nocx_policy()\nocx_project(c FILE "${PROJ}")\nshow(a)\nshow(b)\nshow(c)\n'
    )
    t.conf()
    t.assert_ok()
    tail = ["--", t.ocx, "--project", f"{t.prj}/ocx.toml", "exec", "--"]
    base = [
        t.cmd_of(), "-E", "env", f"OCX_BINARY_PIN={t.ocx}", "OCX_NO_PROJECT=1", "OCX_NO_CONSENT=1", "OCX_NO_UPDATE_CHECK=1",
        "OCX_SELF_UPDATE=manual", "OCX_NO_CONFIG_REFRESH=1",
    ]
    t.assert_elems("a", [*base, "OCX_NO_VERIFY=1", "--unset=OCX_ALLOW_YANKED", *tail])
    t.assert_elems("b", [*base, "OCX_NO_VERIFY=1", "OCX_ALLOW_YANKED=1", *tail])
    t.assert_elems("c", [*base, "--unset=OCX_NO_VERIFY", "--unset=OCX_ALLOW_YANKED", *tail])


@case()
def file_default_and_directory(t):
    t.fixture("basic")
    shutil.copytree(t.dir / "proj", t.dir / "src" / "p")
    for leaf in ("ocx.toml", "ocx.lock"):
        shutil.copy2(t.dir / "proj" / leaf, t.dir / "src" / leaf)
    t.mk("ocx_project(here)\nocx_project(dir FILE p)\nshow(here)\nshow(dir)\n")
    t.conf()
    t.assert_ok()
    t.assert_out(f"E:here|{t.src}/ocx.toml")
    t.assert_out(f"E:dir|{t.src}/p/ocx.toml")
    t.expect(not (t.dir / "src" / ".ocx").exists() and not (t.dir / "src" / "p" / ".ocx").exists(), "configure wrote .ocx into the source tree")


# --- first use, exit codes ------------------------------------------------------------------------

GO_VERSION = 'add_custom_target(go ALL COMMAND ${PY} ${RUNCAP} "${CMAKE_BINARY_DIR}/out.txt" "${CMAKE_BINARY_DIR}/err.txt" -- ${dev_EXEC} ninja --version VERBATIM)\n'


@case(needs="cold")
def cold_first_use(t):
    t.fixture("basic")
    t.ocx_home = t.p("cold")
    t.mk('ocx_project(dev FILE "${PROJ}")\n' + GO_VERSION)
    t.conf()
    t.assert_ok()
    t.expect(t.packages_in(t.ocx_home) == 0, f"configure installed {t.packages_in(t.ocx_home)} package files")
    t.build()
    t.assert_build_ok()
    stdout = (t.dir / "build" / "out.txt").read_text(encoding="utf-8")
    stderr = (t.dir / "build" / "err.txt").read_text(encoding="utf-8")
    t.expect(stdout.strip() == "1.13.2", f"the tool's stdout is not just its version: {stdout!r}")
    t.expect("Downloading" in stderr, "ocx printed no pull progress on stderr")
    t.expect("Downloading" not in stdout and "not found locally" not in stdout, "pull progress reached stdout")
    t.expect(t.packages_in(t.ocx_home) > 0, "the build installed nothing")
    # eager default: the whole selected group (ninja and task) installed
    t.expect(len(packages(t.ocx_home)) == 2, f"expected 2 packages after an eager first use, got {len(packages(t.ocx_home))}")


@case(needs="cold")
def cold_lazy_mode(t):
    t.fixture("basic")
    t.ocx_home = t.p("cold")
    t.mk('ocx_project(dev FILE "${PROJ}" LAZY_MODE always)\n' + GO_VERSION)
    t.conf()
    t.assert_ok()
    t.build()
    t.assert_build_ok()
    t.expect((t.dir / "build" / "out.txt").read_text(encoding="utf-8").strip() == "1.13.2", "the tool did not run")
    t.expect(len(packages(t.ocx_home)) == 1, f"LAZY_MODE always should install only ninja, got {len(packages(t.ocx_home))}")


@case(needs="warm")
def exit_code_reaches_build(t):
    t.fixture("basic")
    t.mk(
        'ocx_project(dev FILE "${PROJ}")\n'
        'add_custom_target(go ALL COMMAND ${PY} ${RUNCAP} "${CMAKE_BINARY_DIR}/out.txt" "${CMAKE_BINARY_DIR}/err.txt" -- ${dev_EXEC} '
        '${PY} -c "import sys; sys.exit(7)" VERBATIM)\n'
    )
    t.conf()
    t.assert_ok()
    t.build()
    t.expect(t.brc != 0, "build passed")
    t.expect((t.dir / "build" / "out.txt.rc").read_text() == "7", "ocx exec did not forward exit code 7")


@case(needs="warm")
def command_not_found_65(t):
    t.fixture("basic")
    t.mk(
        'ocx_project(dev FILE "${PROJ}")\n'
        'add_custom_target(go ALL COMMAND ${PY} ${RUNCAP} "${CMAKE_BINARY_DIR}/out.txt" "${CMAKE_BINARY_DIR}/err.txt" -- ${dev_EXEC} '
        "no-such-tool-xyz VERBATIM)\n"
    )
    t.conf()
    t.assert_ok()
    t.build()
    t.expect(t.brc != 0, "build passed")
    t.expect((t.dir / "build" / "out.txt.rc").read_text() == "65", "a command that resolves nowhere did not exit 65")
    t.assert_in((t.dir / "build" / "err.txt").read_text(), "does not resolve")


# --- refusals at configure, nothing written -------------------------------------------------------


@case()
def stale_lock(t):
    t.fixture("basic")
    stale(t)
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    before = t.tree_listing(t.prj)
    t.conf()
    t.assert_refused("is stale")
    t.assert_out(f"Fix: run: ocx --project {t.prj} lock")
    unchanged(t, before)


@case()
def missing_lock(t):
    t.fixture("basic")
    (t.dir / "proj" / "ocx.lock").unlink()
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    before = t.tree_listing(t.prj)
    t.conf()
    t.assert_refused("has no usable ocx.lock")
    t.assert_out(f"Fix: run: ocx --project {t.prj} lock")
    unchanged(t, before)


@case()
def unknown_group(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}" GROUPS extra nope)\n')
    before = t.tree_listing(t.prj)
    t.conf()
    t.assert_refused(f"group 'nope' is not in {t.prj}/ocx.toml; the known groups are: default, extra")
    unchanged(t, before)


@case()
def unknown_tool(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}" TOOLS ninja nope)\n')
    before = t.tree_listing(t.prj)
    t.conf()
    t.assert_refused("tool 'nope' is no binding of group default")
    t.assert_out("the known bindings are: ninja, task")
    unchanged(t, before)


@case()
def tool_binding_of_other_group(t):
    t.fixture("basic")
    t.mk(
        'ocx_project(a FILE "${PROJ}" TOOLS ninja)\nocx_project(b FILE "${PROJ}" GROUPS extra TOOLS actionlint)\n'
        'ocx_project(c FILE "${PROJ}" GROUPS extra default TOOLS actionlint task)\n'
    )
    t.conf()
    t.assert_ok()
    t.mk('ocx_project(b FILE "${PROJ}" GROUPS extra TOOLS ninja)\n')
    t.conf()
    t.assert_refused("tool 'ninja' is no binding of group extra")
    t.assert_out("the known bindings are: actionlint, lychee")


@case()
def missing_project_file(t):
    (t.dir / "proj").mkdir()
    t.mk('ocx_project(dev FILE "${PROJ}/nope")\n')
    t.conf()
    t.assert_refused(f"there is no project file at {t.prj}/nope")
    t.assert_out("Fix: create it")


# --- the lock across configures ---------------------------------------------------------------------


@case(needs="fake")
def lock_three_configures(t):
    t.fixture("basic")
    t.wrap(log=True)
    t.mk('ocx_project(a FILE "${PROJ}")\nocx_project(b FILE "${PROJ}" GROUPS extra)\nocx_project(c FILE "${PROJ}/ocx.toml" TOOLS ninja)\n')
    t.conf()
    t.assert_ok()
    t.expect(t.log_count(r" status$") == 1, f"configure 1: expected 1 status call, got {t.log_count(r' status$')}")
    # configure 2: the same lock, a new process, status runs again
    t.wrap(log=True)
    t.conf(keep=True)
    t.assert_ok()
    t.expect(t.log_count(r" status$") == 1, f"configure 2: expected 1 status call, got {t.log_count(r' status$')}")
    # configure 3: ocx.toml changed, the lock is stale and the change is seen
    stale(t)
    t.wrap(log=True)
    t.conf(keep=True)
    t.assert_refused("is stale")
    t.expect(t.log_count(r" status$") == 1, "configure 3: expected 1 status call")
    # configure 4: after `ocx lock` the lock is current again
    t.ocx = t.canary
    rc, out = t._run([t.canary, "--project", t.prj, "lock"])
    t.expect(rc == 0, f"ocx lock failed: {out[-200:]}")
    t.conf(keep=True)
    t.assert_ok()


@case(needs="warm")
def lock_reconfigures_build(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}")\nadd_custom_target(go ALL COMMAND ${dev_EXEC} ninja --version)\n')
    t.conf()
    t.assert_ok()
    t.build()
    t.assert_count("Configuring done", 0, t.bout)
    t.build()
    t.assert_count("Configuring done", 0, t.bout)
    for leaf in ("ocx.lock", "ocx.toml"):
        time.sleep(1.1)
        (t.dir / "proj" / leaf).touch()
        t.build()
        t.assert_build_ok()
        t.assert_count("Configuring done", 1, t.bout)
        t.build()
        t.assert_count("Configuring done", 0, t.bout)


# --- scopes -----------------------------------------------------------------------------------------


@case(needs="warm")
def function_and_subdir(t):
    t.fixture("basic")
    (t.dir / "src" / "a").mkdir(parents=True)
    (t.dir / "src" / "b").mkdir(parents=True)
    t.mk(
        'function(setup)\n  ocx_project(dev FILE "${PROJ}")\n  message(STATUS "IN-FUNCTION-SET:${dev_EXEC}")\nendfunction()\nsetup()\n'
        'message(STATUS "TOP-DEFINED:[${dev_EXEC}]")\nadd_subdirectory(a)\nadd_subdirectory(b)\n'
    )
    t.write("src/a/CMakeLists.txt", 'ocx_project(sub FILE "${PROJ}" GROUPS extra)\nmessage(STATUS "A-DEFINED:${sub_EXEC}")\n')
    t.write(
        "src/b/CMakeLists.txt",
        'message(STATUS "B-SUB-VISIBLE:[${sub_EXEC}]")\nocx_get_exec(r1 dev)\nocx_get_exec(r2 sub)\nlist(LENGTH r1 n1)\nlist(LENGTH r2 n2)\n'
        'message(STATUS "B-LENGTHS:${n1}:${n2}")\nget_property(viaprop GLOBAL PROPERTY OCX_EXEC_dev)\n'
        'if(NOT "${viaprop}" STREQUAL "${r1}")\n  message(FATAL_ERROR "property differs from accessor")\nendif()\n'
        "add_custom_target(go ALL COMMAND ${r1} ninja --version COMMAND ${r2} actionlint -version)\n",
    )
    t.conf()
    t.assert_ok()
    for text in ("IN-FUNCTION-SET:", "TOP-DEFINED:[]", "A-DEFINED:", "B-SUB-VISIBLE:[]", "B-LENGTHS:17:19"):
        t.assert_out(text)
    t.build()
    t.assert_build_ok()
    t.assert_in(t.bout, "1.13.2")
    t.assert_in(t.bout, "1.7.")


@case()
def get_exec_unknown(t):
    t.mk("ocx_get_exec(r nope)\n")
    t.conf()
    t.assert_refused("no command prefix named 'nope'")
    t.assert_out("Fix: call ocx_project(nope")


@case(needs="warm")
def add_test(t):
    t.fixture("basic")
    t.mk(
        'enable_testing()\nocx_project(dev FILE "${PROJ}")\nadd_test(NAME ver COMMAND ${dev_EXEC} ninja --version)\n'
        'add_test(NAME bad COMMAND ${dev_EXEC} ${PY} -c "import sys; sys.exit(3)")\nset_tests_properties(bad PROPERTIES WILL_FAIL TRUE)\n'
    )
    t.conf()
    t.assert_ok()
    t.ctest()
    t.assert_ok()
    t.assert_out("1.13.2")
    t.assert_out("100% tests passed")


@case(needs="warm")
def execute_process(t):
    t.fixture("basic")
    t.mk(
        'ocx_project(dev FILE "${PROJ}")\n'
        "execute_process(COMMAND ${dev_EXEC} ninja --version OUTPUT_VARIABLE out ERROR_VARIABLE err RESULT_VARIABLE rc)\n"
        'message(STATUS "RC:${rc} OUT:[${out}] ERR:[${err}]")\n'
        'execute_process(COMMAND ${dev_EXEC} ${PY} -c "import sys; sys.exit(9)" RESULT_VARIABLE rc)\nmessage(STATUS "RC2:${rc}")\n'
    )
    t.conf()
    t.assert_ok()
    t.assert_out("RC:0 OUT:[1.13.2")
    t.assert_out("ERR:[]")
    t.assert_out("RC2:9")


@case(needs="warm")
def project_script_mode(t):
    t.fixture("basic")
    script = t.write(
        "s.cmake",
        f'include("{t.module}")\nocx_project(dev FILE "${{PROJ}}")\n'
        "execute_process(COMMAND ${dev_EXEC} ninja --version OUTPUT_VARIABLE out RESULT_VARIABLE rc)\n"
        'message(STATUS "RC:${rc} OUT:[${out}]")\nocx_get_exec(again dev)\nlist(LENGTH again n)\nmessage(STATUS "LEN:${n}")\n',
    )
    t.run_script(script)
    t.assert_ok()
    t.assert_out("RC:0 OUT:[1.13.2")
    t.assert_out("LEN:17")


@case()
def script_targets_refused(t):
    t.fixture("basic")
    script = t.write("s.cmake", f'include("{t.module}")\nocx_project(dev FILE "${{PROJ}}" TARGETS)\n')
    t.run_script(script)
    t.assert_refused("TARGETS needs a project")


@case()
def script_root_refused(t):
    t.env["ID"] = ninja(t)
    for kind in ("ROOT", "TARGETS"):
        script = t.write("s.cmake", f'include("{t.module}")\nocx_package(py PACKAGES "$ENV{{ID}}" {kind})\n')
        t.run_script(script)
        t.assert_refused("TARGETS and ROOT need a project")


# --- packages ---------------------------------------------------------------------------------------


@case(needs="warm")
def package_exec_form(t):
    t.env.update(ID1=ninja(t), ID2=task(t))
    t.mk(
        'ocx_package(tools PACKAGES "$ENV{ID1}" "$ENV{ID2}")\n'
        "add_custom_target(go ALL COMMAND ${tools_EXEC} ninja --version COMMAND ${tools_EXEC} task --version)\n"
    )
    t.conf()
    t.assert_ok()
    t.build()
    t.assert_build_ok()
    t.assert_in(t.bout, "1.13.2")
    t.expect(re.search(r"(?m)^[0-9]+\.[0-9]+\.[0-9]+$", t.bout) is not None, "no version line")
    t.expect(len(re.findall(r"(?m)^(v?[0-9]+\.[0-9]+\.[0-9]+)", t.bout)) >= 2, "the second tool printed no version")


@case()
def package_needs_packages(t):
    t.mk("ocx_package(tools)\n")
    t.conf()
    t.assert_refused("PACKAGES is missing")


@case()
def package_tools_needs_targets(t):
    t.env["ID1"] = ninja(t)
    t.mk('ocx_package(tools PACKAGES "$ENV{ID1}" TOOLS ninja)\n')
    t.conf()
    t.assert_refused("TOOLS filters targets")


@case(needs="fake")
def calls_exec_form_only_status(t):
    t.fixture("basic")
    t.wrap(log=True)
    t.env["ID1"] = ninja(t)
    t.mk('ocx_project(dev FILE "${PROJ}" GROUPS extra TOOLS actionlint)\nocx_package(tools PACKAGES "$ENV{ID1}")\n')
    t.conf()
    t.assert_ok()
    other = [line for line in t.log_lines() if not re.search(r" (version|status)$", line)]
    t.expect(not other, f"unexpected ocx call: {other[:2]}")
    t.expect(t.log_count(r" status$") == 1, "expected exactly one status call")
    t.expect(not (t.dir / "proj" / ".ocx").exists(), "configure wrote .ocx into the project")


@case(needs="warm+fake")
def calls_targets_status_and_env(t):
    t.fixture("basic")
    t.wrap(log=True)
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS)\n')
    t.conf()
    t.assert_ok()
    other = [line for line in t.log_lines() if not re.search(r" (version|status|env)( |$)", line)]
    t.expect(not other, "unexpected ocx call")
    t.expect(t.log_count(r" env$") == 1, f"expected exactly one env call, got {t.log_count(r' env$')}")
    t.expect(t.log_count(r" status$") == 1, "expected exactly one status call")


# --- verification ------------------------------------------------------------------------------------

SHOWENV = "add_custom_target(go ALL COMMAND ${dev_EXEC} ${PY} ${SHOWENV})\n"


@case(needs="warm")
def verify_dropped(t):
    t.fixture("basic")
    t.env.update(OCX_NO_VERIFY="1", OCX_ALLOW_YANKED="1")
    t.mk('ocx_project(dev FILE "${PROJ}")\n' + SHOWENV)
    t.conf()
    t.assert_ok()
    t.build()
    t.assert_build_ok()
    env = t.child_env()
    t.expect(any(line.startswith("OCX_BINARY_PIN=") for line in env), "the child printed no OCX_ variable at all")
    t.expect(not any(line.startswith("OCX_NO_VERIFY") for line in env), "OCX_NO_VERIFY reached the child")
    t.expect(not any(line.startswith("OCX_ALLOW_YANKED") for line in env), "OCX_ALLOW_YANKED reached the child")


@case(needs="warm")
def verify_allowed(t):
    t.fixture("basic")
    t.mk('ocx_policy(ALLOW_UNVERIFIED)\nocx_project(dev FILE "${PROJ}")\n' + SHOWENV)
    t.conf()
    t.assert_ok()
    t.build()
    t.assert_build_ok()
    env = t.child_env()
    t.expect("OCX_NO_VERIFY=1" in env, "OCX_NO_VERIFY=1 did not reach the child")
    t.expect(not any(line.startswith("OCX_ALLOW_YANKED") for line in env), "OCX_ALLOW_YANKED reached the child")


@case(needs="warm")
def yanked_allowed(t):
    t.fixture("basic")
    t.env["OCX_NO_VERIFY"] = "1"
    t.mk('ocx_policy(ALLOW_YANKED)\nocx_project(dev FILE "${PROJ}")\n' + SHOWENV)
    t.conf()
    t.assert_ok()
    t.build()
    t.assert_build_ok()
    env = t.child_env()
    t.expect("OCX_ALLOW_YANKED=1" in env, "OCX_ALLOW_YANKED=1 did not reach the child")
    t.expect(not any(line.startswith("OCX_NO_VERIFY") for line in env), "ambient OCX_NO_VERIFY reached the child")


# --- inherited environment -----------------------------------------------------------------------------
# A bad OCX_LAZY_MODE already fails the bootstrap handshake, so "reaches ocx untouched" is shown by effect:
# the environment's lazy choice defers the packages (targets_environment_lazy) and the child sees the variable here.


@case(needs="warm")
def inherit_child_and_cache(t):
    t.fixture("basic")
    proxy = "http://user:pw-9912@127.0.0.1:9"
    t.env.update(OCX_LAZY_MODE="always", OCX_FAKE_TOKEN="s3cr3t-token-4711", HTTPS_PROXY=proxy, OCX_OFFLINE="1")
    t.mk('ocx_project(dev FILE "${PROJ}")\nadd_custom_target(go ALL COMMAND ${dev_EXEC} ${PY} ${SHOWENV} HTTPS_PROXY)\n')
    t.conf()
    t.assert_ok()
    t.build()
    t.expect(t.brc == 0, f"build failed: {t.berr[-300:]}")
    lines = t.bout.splitlines()
    for want in ("OCX_LAZY_MODE=always", "OCX_FAKE_TOKEN=s3cr3t-token-4711", f"HTTPS_PROXY={proxy}", "OCX_OFFLINE=1", f"OCX_HOME={t.ocx_home}"):
        t.expect(want in lines, f"the child lacks {want}")
    for secret in ("s3cr3t-token-4711", "pw-9912"):
        t.expect(not t.tree_contains(t.dir / "build", secret), f"{secret} appears in the build tree")
    cache = (t.dir / "build" / "CMakeCache.txt").read_text(encoding="utf-8")
    t.expect(re.search(r"OCX_LAZY_MODE|OCX_OFFLINE|OCX_HOME|HTTPS_PROXY", cache) is None, "an inherited variable is in CMakeCache.txt")


# --- semicolons ---------------------------------------------------------------------------------------


@case()
def semi_exec_option(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}" EXEC_OPTIONS --env "K=a;b")\n')
    t.conf()
    t.assert_refused("contains a semicolon: K=a;b")
    t.assert_out("Fix: use a value without ';'")


@case()
def semi_lazy_mode(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}" LAZY_MODE "a;b")\n')
    t.conf()
    t.assert_refused("contains a semicolon: a;b")


@case()
def semi_package_id(t):
    t.mk('ocx_package(dev PACKAGES "ocx.sh/a/b:1;ocx.sh/c/d:2")\n')
    t.conf()
    t.assert_refused("contains a semicolon")


@case()
def package_id_option(t):
    for word in ("--offline", "--"):
        t.mk(f'ocx_package(dev PACKAGES {word} ocx.sh/a/b:1)\n')
        t.conf()
        t.assert_refused(f"the package '{word}' starts with '-'")
        t.assert_out("Fix: put options in EXEC_OPTIONS")


@case()
def semi_file(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ};x/ocx.toml")\n')
    t.conf()
    t.assert_refused("ocx_project: argument 2 contains a semicolon")


@case()
def semi_default_variable(t):
    t.fixture("basic")
    t.mk('set(OCX_SELF_UPDATE "manual;x")\nocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("OCX_SELF_UPDATE contains a semicolon")


@case()
def semi_in_source_dir(t):
    semi = t.dir / "p;q"
    shutil.copytree(FIXTURES / "basic", semi)
    t.env["SEMI_DIR"] = posix(semi)
    t.mk('ocx_project(dev FILE "$ENV{SEMI_DIR}")\n')
    t.conf()
    t.assert_refused("ocx_project: argument 2 contains a semicolon")


# --- generator expressions ----------------------------------------------------------------------------
# CMake evaluates a '$<' of the exec prefix in add_custom_command and add_test: the build would run other
# arguments than the configure checked.


@case()
def genex_exec_option(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}" EXEC_OPTIONS --env "K=\\$<1:E>")\n')
    t.conf()
    t.assert_refused("contains a generator expression: K=$<1:E>")
    t.assert_out("Fix: use a value without '$<'")


@case()
def genex_root_arguments(t):
    t.fixture("basic")
    t.mk('set(OCX_ARGS "--offline;\\$<1:E>")\nocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("OCX_ARGS contains a generator expression")


@case(skip={"windows": "a file name cannot hold '<' on Windows"})
def genex_in_source_dir(t):
    genex = t.dir / "g$<1:E>x"
    shutil.copytree(FIXTURES / "basic", genex)
    t.env["GENEX_DIR"] = posix(genex)
    t.mk('ocx_project(dev FILE "$ENV{GENEX_DIR}")\n')
    t.conf()
    t.assert_refused("ocx_project: argument 2 contains a generator expression")


@case()
def empty_argument(t):
    t.fixture("basic")
    t.mk('set(unset_thing "")\nocx_project(dev FILE "${PROJ}" GROUPS "${unset_thing}")\n')
    t.conf()
    t.assert_refused("ocx_project: the argument after GROUPS is empty")
    t.assert_out("Fix: set the variable that holds it before the call, or drop that argument")
    t.mk('ocx_project("" FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("ocx_project: the name is empty")


# The literal 0.4 rewrite ocx_project(NAME TOOLS BINS jq) gives ocx_project(TOOLS TOOLS jq): a keyword is no name.
@case()
def keyword_as_name(t):
    t.fixture("basic")
    for body in (
        "ocx_project(TOOLS TOOLS jq)",
        "ocx_project(GROUPS GROUPS default)",
        'ocx_project(FILE "${PROJ}")',
        "ocx_project(LAZY_MODE LAZY_MODE never)",
        "ocx_package(TARGETS PACKAGES x)",
        "ocx_package(PACKAGES PACKAGES x)",
        "ocx_package(LAZY_MODE PACKAGES x)",
    ):
        t.mk(body + "\n")
        t.conf()
        command, word = body.split("(")[0], body.split("(")[1].split(" ")[0]
        t.assert_refused(f"{command}: the name '{word}' is a keyword of the command")
        t.assert_out(f"Fix: give the name first and use a name that is no keyword, for example {command}(tools ...)")
        t.assert_no_out("got:")


@case()
def bad_names(t):
    t.fixture("basic")
    for body, text in (
        ('ocx_project(ocx FILE "${PROJ}")', "'ocx' is not a usable name"),
        ('ocx_project("a b" FILE "${PROJ}")', "'a b' is not a usable name"),
        ('ocx_project(dev other FILE "${PROJ}")', "expected exactly one name before the keywords, got: dev;other"),
    ):
        t.mk(body + "\n")
        t.conf()
        t.assert_refused(text)


# --- target form ----------------------------------------------------------------------------------------


@case(needs="warm")
def targets_basic(t):
    t.fixture("basic")
    t.mk(
        'ocx_project(dev FILE "${PROJ}" TARGETS)\nforeach(t dev::ninja dev::task)\n  if(NOT TARGET ${t})\n    message(FATAL_ERROR "no target ${t}")\n  endif()\n'
        "  get_target_property(loc ${t} IMPORTED_LOCATION)\n  get_target_property(glob ${t} IMPORTED_GLOBAL)\n  get_target_property(type ${t} TYPE)\n"
        '  message(STATUS "T:${t} global=${glob} type=${type} loc=${loc}")\nendforeach()\n'
        "add_custom_target(go ALL COMMAND dev::ninja --version COMMAND $<TARGET_FILE:dev::task> --version)\n"
    )
    t.conf()
    t.assert_ok()
    t.expect(
        re.search(rf"T:dev::ninja global=TRUE type=EXECUTABLE loc={re.escape(t.prj)}/\.ocx/toolchain/links/default/ninja/content/ninja{EXE}( |$)", t.flat) is not None,
        "the ninja target is not the project link",
    )
    t.assert_no_out("dev::actionlint")
    t.build()
    t.expect(t.brc == 0, f"build failed: {t.berr[-300:]}")
    t.assert_in(t.bout, "1.13.2")
    # the exec form is set as well
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS)\nshow(dev)\n')
    t.conf()
    t.assert_ok()
    t.assert_out("E:dev|exec")


@case(needs="warm")
def targets_groups(t):
    t.fixture("basic")
    t.mk(
        'ocx_project(dev FILE "${PROJ}" GROUPS extra TARGETS)\nforeach(t dev::actionlint dev::lychee dev::ninja)\n  if(TARGET ${t})\n    message(STATUS "EXISTS:${t}")\n  endif()\nendforeach()\n'
    )
    t.conf()
    t.assert_ok()
    t.assert_out("EXISTS:dev::actionlint")
    t.assert_out("EXISTS:dev::lychee")
    t.assert_no_out("EXISTS:dev::ninja")


@case(needs="warm")
def targets_tools_filter(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}" TOOLS ninja TARGETS)\nforeach(t dev::ninja dev::task)\n  if(TARGET ${t})\n    message(STATUS "EXISTS:${t}")\n  endif()\nendforeach()\n')
    t.conf()
    t.assert_ok()
    t.assert_out("EXISTS:dev::ninja")
    t.assert_no_out("EXISTS:dev::task")


@case(needs="warm")
def targets_unknown_tool(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}" TOOLS ninja nope TARGETS)\n')
    t.conf()
    t.assert_refused("tool 'nope' of dev was not found in the reported PATH rows")
    t.assert_out("the reported tools are: ninja, task")


@case()
def targets_ocx_name(t):
    t.fixture("basic")
    t.mk('ocx_project(ocx FILE "${PROJ}" TARGETS)\n')
    t.conf()
    t.assert_refused("'ocx' is not a usable name")


@case(needs="warm")
def targets_second_directory(t):
    t.fixture("basic")
    (t.dir / "src" / "sub").mkdir(parents=True)
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS)\nadd_subdirectory(sub)\nadd_custom_target(go ALL COMMAND dev::ninja --version)\n')
    t.write("src/sub/CMakeLists.txt", 'ocx_project(dev FILE "${PROJ}" TARGETS)\nocx_project(dev FILE "${PROJ}" TARGETS)\nmessage(STATUS "SECOND-OK")\n')
    t.conf()
    t.assert_ok()
    t.assert_out("SECOND-OK")
    t.build()
    t.assert_build_ok()
    t.assert_in(t.bout, "1.13.2")


@case(needs="warm")
def targets_entrypoint(t):
    t.fixture("pipx")
    t.allowed_warnings.append("targets are shims")
    t.mk('ocx_project(px FILE "${PROJ}" TARGETS)\nif(NOT TARGET px::pipx)\n  message(FATAL_ERROR "no px::pipx")\nendif()\nadd_custom_target(go ALL COMMAND px::pipx --version)\n')
    t.conf()
    t.assert_ok()
    t.assert_count("targets are shims", 1)
    # an entry-point launcher starts ocx, so the build needs the pin even though the package is installed
    t.env["OCX_BINARY_PIN"] = t.canary
    t.build()
    t.expect(t.brc == 0, f"build failed: {t.berr[-300:]}")
    t.assert_in(t.bout, "1.21")


@case(needs="warm")
def targets_package(t):
    t.env.update(ID1=ninja(t), ID2=task(t))
    t.mk(
        'ocx_package(tools PACKAGES "$ENV{ID1}" "$ENV{ID2}" TARGETS TOOLS ninja)\nif(NOT TARGET tools::ninja OR TARGET tools::task)\n  message(FATAL_ERROR "wrong targets")\nendif()\n'
        "add_custom_target(go ALL COMMAND tools::ninja --version)\n"
    )
    t.conf()
    t.assert_ok()
    t.build()
    t.assert_build_ok()
    t.assert_in(t.bout, "1.13.2")


@case(needs="warm")
def targets_lazy_warns_once(t):
    t.fixture("lazy")
    t.allowed_warnings.append("targets are shims")
    t.mk('ocx_project(a FILE "${PROJ}" TARGETS)\nocx_project(b FILE "${PROJ}" TARGETS)\nadd_custom_target(go ALL COMMAND a::ninja --version)\n')
    t.conf()
    t.assert_ok()
    t.assert_count("targets are shims", 1)
    t.assert_out("OCX_BINARY_PIN or ocx on PATH, and the same OCX_HOME")
    t.assert_out("The exec form a_EXEC needs none of this")
    t.assert_out("OCX_NO_VERIFY or OCX_ALLOW_YANKED")
    t.assert_out("build-tool defaults")
    # the shim runs when the build has OCX_BINARY_PIN and OCX_HOME
    t.env["OCX_BINARY_PIN"] = t.canary
    t.build()
    t.expect(t.brc == 0, f"shim build failed: {t.berr[-300:]}")
    t.assert_in(t.bout, "1.13.2")


@case(needs="warm")
def targets_lazy_shim_needs_pin(t):
    t.fixture("lazy")
    t.allowed_warnings.append("targets are shims")
    t.mk(
        'ocx_project(a FILE "${PROJ}" TARGETS)\n'
        'add_custom_target(go ALL COMMAND ${PY} ${RUNCAP} "${CMAKE_BINARY_DIR}/out.txt" "${CMAKE_BINARY_DIR}/err.txt" -- $<TARGET_FILE:a::ninja> --version)\n'
    )
    t.conf()
    t.assert_ok()
    t.build()
    t.expect(t.brc != 0, "the shim ran without a pin and without ocx on PATH")
    t.expect((t.dir / "build" / "out.txt.rc").read_text() == "78", "the shim did not exit 78")
    t.assert_in((t.dir / "build" / "err.txt").read_text(), "OCX_BINARY_PIN")


@case(needs="warm")
def targets_environment_lazy(t):
    t.fixture("basic")
    t.allowed_warnings.append("targets are shims")
    t.env["OCX_LAZY_MODE"] = "always"
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS)\n')
    t.conf()
    t.assert_ok()
    t.assert_count("targets are shims", 1)


# --- ROOT -------------------------------------------------------------------------------------------------


def python3(t):
    return t.pkg_id("surf", "Python3")


@case(needs="warm")
def root_python3(t):
    t.env["ID"] = python3(t)
    t.mk(
        'ocx_package(Python3 PACKAGES "$ENV{ID}" ROOT)\nfind_package(Python3 COMPONENTS Interpreter REQUIRED)\n'
        'message(STATUS "PY:${Python3_EXECUTABLE}")\nmessage(STATUS "ROOT:$CACHE{Python3_ROOT}")\n'
    )
    t.conf()
    t.assert_ok()
    t.assert_out(f"PY:{t.ocx_home}/packages/")
    t.assert_out(f"ROOT:{t.ocx_home}/packages/")
    t.expect(re.search(r"(?m)^Python3_ROOT:PATH=", (t.dir / "build" / "CMakeCache.txt").read_text(encoding="utf-8")) is not None, "no Python3_ROOT cache entry")


@case(needs="warm")
def root_prefix_rule(t):
    t.env.update(ID1=python3(t), ID2=ninja(t))
    t.mk('ocx_package(Py PACKAGES "$ENV{ID1}" "$ENV{ID2}" ROOT)\nmessage(STATUS "ROOT:$CACHE{Py_ROOT}")\n')
    t.conf()
    t.assert_ok()
    # python has PATH <pkg>/content/bin -> <pkg>/content (Linux, macOS); ninja has PATH <pkg>/content -> itself
    match = re.search(r"(?m)^-- ROOT:(.*)$", t.out)
    prefixes = match.group(1).split(";") if match else []
    t.expect(len(prefixes) >= 2, f"expected two prefixes at least, got: {prefixes}")
    t.expect(all(p.endswith("/content") for p in prefixes) or WINDOWS, f"unexpected prefixes: {prefixes}")
    t.expect(any(p.endswith("/content") for p in prefixes), "no prefix is a package's content directory")


@case(needs="warm")
def root_dir_dropped(t):
    t.mk(
        'set(Foo_DIR /stale/dir CACHE PATH "" FORCE)\nocx_package(Foo PACKAGES "$ENV{ID}" ROOT)\nif(DEFINED CACHE{Foo_DIR})\n  message(STATUS "FOO_DIR:kept")\nelse()\n'
        '  message(STATUS "FOO_DIR:dropped")\nendif()\nmessage(STATUS "FOOROOT:$CACHE{Foo_ROOT}")\n'
    )
    t.env["ID"] = ninja(t)
    t.conf()
    t.assert_ok()
    t.assert_out("FOO_DIR:dropped")
    root1 = re.search(r"(?m)^-- FOOROOT:(.*)$", t.out)
    t.conf(keep=True)
    t.assert_ok()
    t.assert_out("FOO_DIR:kept")
    t.env["ID"] = task(t)
    t.conf(keep=True)
    t.assert_ok()
    t.assert_out("FOO_DIR:dropped")
    # the cache entry follows the package set (FORCE)
    root3 = re.search(r"(?m)^-- FOOROOT:(.*)$", t.out)
    t.expect(bool(root3 and root3.group(1)) and (not root1 or root3.group(1) != root1.group(1)), "Foo_ROOT did not follow the package")


@case()
def platform_without_root(t):
    t.env["ID"] = ninja(t)
    t.mk('ocx_package(Foo PACKAGES "$ENV{ID}" PLATFORM linux/amd64)\n')
    t.conf()
    t.assert_refused("PLATFORM has no use without ROOT")


def host_platform():
    import platform

    arch = "arm64" if platform.machine().lower() in ("arm64", "aarch64") else "amd64"
    return f"{'windows' if WINDOWS else 'darwin' if MACOS else 'linux'}/{arch}"


@case(needs="warm+fake")
def root_platform(t):
    t.wrap(log=True)
    t.env["ID"] = ninja(t)
    t.mk(
        f'ocx_package(Foo PACKAGES "$ENV{{ID}}" ROOT PLATFORM {host_platform()} TARGETS)\nmessage(STATUS "ROOT:$CACHE{{Foo_ROOT}}")\n'
        'if(NOT TARGET Foo::ninja)\n  message(FATAL_ERROR "no target")\nendif()\n'
    )
    t.conf()
    t.assert_ok()
    t.expect(t.log_count(rf"package env -p {re.escape(host_platform())} ") == 1, f"expected one 'package env -p {host_platform()}' call")
    t.expect(t.log_count(r"package env (--lazy-mode [a-z]+ )?ocx.sh") == 1, "expected one 'package env' call without -p for TARGETS")


@case(needs="fake")
def root_platform_libc_verbatim(t):
    # a libc-qualified platform reaches ocx as one argument, unchanged; ocx decides whether it matches
    body = t.answer(
        '{"schema_version":2,"command":"package env","exit_code":64,"error":{"kind":"usage","message":"stand-in","retryable":false,"context":{}}}',
        "error: stand-in",
        64,
    )
    t.wrap(log=True, on=[("* package env*", body)])
    t.env["ID"] = ninja(t)
    t.mk('ocx_package(Foo PACKAGES "$ENV{ID}" ROOT PLATFORM linux/arm64+libc.musl)\n')
    t.conf()
    t.assert_refused("ocx package env exited 64")
    t.expect(t.log_count(r"package env -p linux/arm64\+libc\.musl ocx\.sh") == 1, "expected one 'package env -p linux/arm64+libc.musl' call")


@case(needs="fake")
def root_bad_platform(t):
    t.wrap(log=True)
    t.env["ID"] = ninja(t)
    t.mk('ocx_package(Foo PACKAGES "$ENV{ID}" ROOT PLATFORM bogus/os)\n')
    t.conf()
    t.assert_refused("ocx package env exited 64")
    t.expect(t.log_count(r"package env") == 1, "ocx was called more than once (retry?)")


@case(needs="cold")
def root_deferred_refused(t):
    t.ocx_home = t.p("cold")
    t.env["ID"] = ninja(t)
    t.mk('ocx_package(Foo PACKAGES "$ENV{ID}" ROOT LAZY_MODE always)\n')
    t.conf()
    t.assert_refused("the package is deferred, its PATH row")
    t.assert_out("Fix: pass LAZY_MODE never on this call")
    t.expect(t.packages_in(t.ocx_home) == 0, "a deferred ROOT installed something")
    cache = t.dir / "build" / "CMakeCache.txt"
    t.expect(not (cache.exists() and "Foo_ROOT" in cache.read_text(encoding="utf-8")), "Foo_ROOT was cached")


# --- offline ----------------------------------------------------------------------------------------------
# This replaces the "Offline determinism" CI job of the 0.6 module: a warm store, OCX_ARGS=--offline and a proxy
# that refuses every connection, so a configure or build that reaches for the network fails.

DEAD_PROXY = {"HTTPS_PROXY": "http://127.0.0.1:9", "HTTP_PROXY": "http://127.0.0.1:9", "ALL_PROXY": "http://127.0.0.1:9"}


@case(needs="warm")
def offline_warm(t):
    t.fixture("basic")
    t.env.update(OCX_ARGS="--offline", **DEAD_PROXY)
    t.env["ID"] = python3(t)
    t.mk(
        'ocx_project(dev FILE "${PROJ}" TARGETS)\nocx_package(py PACKAGES "$ENV{ID}" ROOT)\n'
        "add_custom_target(go ALL COMMAND ${dev_EXEC} ninja --version COMMAND dev::task --version)\n"
    )
    t.conf()
    t.assert_ok()
    t.build()
    t.expect(t.brc == 0, f"offline build failed: {t.berr[-300:]}")
    t.assert_in(t.bout, "1.13.2")


@case(needs="cold")
def offline_cold_fails(t):
    t.fixture("basic")
    t.ocx_home = t.p("cold")
    t.env.update(OCX_ARGS="--offline", **DEAD_PROXY)
    # the exec form moves no bytes at configure: it configures, and the first use fails with ocx's own error
    t.mk(
        'ocx_project(dev FILE "${PROJ}")\n'
        'add_custom_target(go ALL COMMAND ${PY} ${RUNCAP} "${CMAKE_BINARY_DIR}/out.txt" "${CMAKE_BINARY_DIR}/err.txt" -- ${dev_EXEC} ninja --version VERBATIM)\n'
    )
    t.conf()
    t.assert_ok()
    t.build()
    t.expect(t.brc != 0, "an offline first use on a cold store passed")
    t.expect(t.packages_in(t.ocx_home) == 0, "an offline run installed something")
    t.expect(re.search(r"offline|cannot|not found|unavailable", (t.dir / "build" / "err.txt").read_text(), re.I) is not None, "ocx printed no error")
    # the target form installs at configure: ocx's own error becomes the refusal
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS)\n')
    t.conf()
    t.assert_refused("ocx env exited")


# --- errors -----------------------------------------------------------------------------------------------


@case(needs="fake")
def error_75_no_retry(t):
    t.fixture("basic")
    body = t.answer(
        '{"schema_version":2,"command":"status","exit_code":75,"error":{"kind":"unavailable","message":"the registry flaked","retryable":true,"context":{}}}',
        "error: the registry flaked",
        75,
    )
    t.wrap(log=True, on=[("* status*", body)])
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("ocx status exited 75 (transient, run again): the registry flaked")
    t.assert_out("Fix: run the configure again")
    t.expect(t.log_count(r" status$") == 1, f"status was called {t.log_count(r' status$')} times, expected 1 (a retry?)")


@case(needs="fake")
def error_unknown_code_and_slug(t):
    t.fixture("basic")
    body = t.answer(
        '{"schema_version":2,"command":"status","exit_code":99,"error":{"kind":"from_the_future","detail":"brand_new_slug","message":"something new","extra":[1,2],"retryable":false,"context":{}}}',
        "error: something new",
        99,
    )
    t.wrap(log=True, on=[("* status*", body)])
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("ocx status exited 99 (brand_new_slug): something new")
    t.assert_out("Fix: fix the cause ocx names above")
    t.expect(t.log_count(r" status$") == 1, "status was called more than once")


@case(needs="fake")
def error_not_json(t):
    t.fixture("basic")
    t.wrap(log=True, on=[("* status*", t.answer("this is not json", "error: plain text from stderr", 1))])
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("ocx status exited 1: error: plain text from stderr")


@case(needs="fake")
def error_exit_code_only(t):
    t.fixture("basic")
    t.wrap(log=True, on=[("* status*", t.answer("", "", 79))])
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("ocx status exited 79: no message")


@case(needs="fake")
def error_env_call(t):
    t.fixture("basic")
    t.wrap(log=True)
    t.mk('ocx_project(dev FILE "${PROJ}" GROUPS extra TARGETS EXEC_OPTIONS --clean LAZY_MODE bogus)\n')
    t.conf()
    t.assert_refused("ocx env exited 64")
    t.assert_out("bogus")
    t.expect(t.log_count(r" env ") == 1, "env was called more than once")


# --- removed names ----------------------------------------------------------------------------------------


@case()
def removed_ocx_index(t):
    t.mk("ocx_index(FIND)\n")
    t.conf()
    t.assert_refused("ocx_index was removed in find_ocx 0.5")
    t.assert_out("OCX_ARGS")
    t.assert_out("--frozen")
    t.assert_out("refresh a committed index with: ocx index update --index <dir> <package>...")


@case()
def removed_floating(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    t.conf("-DOCX_ALLOW_FLOATING=ON")
    t.assert_refused("OCX_ALLOW_FLOATING was removed")
    t.assert_out("ocx.lock")
    t.assert_out("--index <dir>")
    t.assert_out("pin an ocx_package identifier by its @sha256 digest")
    t.env["OCX_ALLOW_FLOATING"] = "1"
    t.conf()
    t.assert_refused("OCX_ALLOW_FLOATING was removed")


@case()
def removed_refresh(t):
    t.mk("ocx_package(a PACKAGES x)\n")
    t.conf("-DOCX_REFRESH=ON")
    t.assert_refused("OCX_REFRESH was removed")
    t.assert_out("ocx --project <dir> lock")
    t.assert_out("--remote")
    t.env["OCX_REFRESH"] = "1"
    t.conf()
    t.assert_refused("OCX_REFRESH was removed")


@case()
def removed_pull(t):
    t.mk("ocx_policy()\n")
    t.conf("-DOCX_PULL=ON")
    t.assert_refused("OCX_PULL was removed")
    t.assert_out("TARGETS")
    t.assert_out("ocx pull")
    t.env["OCX_PULL"] = "1"
    t.conf()
    t.assert_refused("OCX_PULL was removed")


# Every keyword of 0.4 that 0.5 dropped, in a call of its own: (call, keyword, text of the fix).
GONE_KEYWORDS = [
    ('ocx_project(NAME dev TOOLS ninja)', "NAME", "put the name first, as in ocx_project(<name> ...)"),
    ('ocx_package(NAME a PACKAGE x)', "NAME", "ocx_package(<name> PACKAGES <id>...)"),
    ('ocx_project(dev TOML "${PROJ}/ocx.toml")', "TOML", "use FILE <ocx.toml or its directory>"),
    ('ocx_project(dev LOCK "${PROJ}/ocx.lock")', "LOCK", "the lock is the ocx.lock beside the project file"),
    ('ocx_project(dev PLATFORM linux/arm64)', "PLATFORM", "ROOT PLATFORM <platform>"),
    ('ocx_package(a PACKAGE x)', "PACKAGE", "use PACKAGES <id>..."),
    ('ocx_project(dev FILE "${PROJ}" GROUPS extra BINS ninja)', "BINS", "drop it when you only run tools through the prefix"),
    ('ocx_package(a PACKAGES x BINS ninja)', "BINS", "with TARGETS use TOOLS <tool>... to pick executables"),
    ('ocx_project(dev FILE "${PROJ}" PULL)', "PULL", "use TARGETS or, for a prefix, ROOT to install at configure"),
    ('ocx_package(a PACKAGES x PULL)', "PULL", "use TARGETS or, for a prefix, ROOT to install at configure"),
    ('ocx_package(a PACKAGES x NO_ROOT)', "NO_ROOT", "ROOT is opt-in now"),
    ('ocx_package(a PACKAGES x INDEX idx)', "INDEX", "use --index <dir> in OCX_ARGS"),
    ('ocx_package(a PACKAGES x NO_INDEX)', "NO_INDEX", "use --remote in OCX_ARGS"),
    ('ocx_project(dev FILE "${PROJ}" CONFIG c.toml)', "CONFIG", "use --config <file> in OCX_ARGS"),
    ('ocx_package(a PACKAGES x CONFIG c.toml)', "CONFIG", "or the environment variable OCX_CONFIG"),
    ('ocx_project(dev FILE "${PROJ}" NO_CONFIG)', "NO_CONFIG", "use the environment variable OCX_NO_CONFIG"),
    ('ocx_package(a PACKAGES x NO_CONFIG)', "NO_CONFIG", "use the environment variable OCX_NO_CONFIG"),
    ('ocx_project(dev FILE "${PROJ}" PATCH_SNAPSHOT s.json)', "PATCH_SNAPSHOT", "use the environment variable OCX_PATCH_SNAPSHOT"),
    ('ocx_package(a PACKAGES x PATCH_SNAPSHOT s.json)', "PATCH_SNAPSHOT", "use the environment variable OCX_PATCH_SNAPSHOT"),
    ('ocx_policy(SIGSTORE_TRUSTED_ROOT root.json)', "SIGSTORE_TRUSTED_ROOT", "the trusted_root key of a sigstore.<fulcio host> table"),
]


@case()
def removed_keywords(t):
    t.fixture("basic")
    # no ocx exists: a refusal that names the keyword came before the binary was resolved, so before any call
    t.ocx = posix(t.dir / "missing" / "ocx")
    for call, keyword, fix in GONE_KEYWORDS:
        t.mk(call + "\n")
        t.conf()
        command = call.split("(", 1)[0]
        t.assert_refused(f"{command}: {keyword} was removed in find_ocx 0.5")
        t.assert_out(fix)
    # only the exact upper-case word is a keyword: a lower-case one is a value
    t.mk('ocx_project(dev FILE "${PROJ}" GROUPS pull)\n')
    t.conf()
    t.assert_no_out("was removed")


# One 0.4 variable per configure, as -D: the refusal names the form that replaces it.
GONE_VARIABLES = [
    ("OCX_INDEX", "--index <dir> in OCX_ARGS"),
    ("OCX_FROZEN", "--frozen in OCX_ARGS"),
    ("OCX_OFFLINE", "--offline in OCX_ARGS"),
    ("OCX_REMOTE", "--remote in OCX_ARGS"),
    ("OCX_JOBS", "--jobs <n> in OCX_ARGS"),
    ("OCX_CONFIG", "--config <file> in OCX_ARGS"),
    ("OCX_HOME", "the environment variable OCX_HOME"),
    ("OCX_NO_CONFIG", "the environment variable OCX_NO_CONFIG"),
    ("OCX_MIRRORS", "the environment variable OCX_MIRRORS"),
    ("OCX_INSECURE_REGISTRIES", "the environment variable OCX_INSECURE_REGISTRIES"),
    ("OCX_DEFAULT_REGISTRY", "the environment variable OCX_DEFAULT_REGISTRY"),
    ("OCX_MANAGED_CONFIG", "the environment variable OCX_MANAGED_CONFIG"),
    ("OCX_PATCHES", "the environment variable OCX_PATCHES"),
    ("OCX_PATCH_SNAPSHOT", "the environment variable OCX_PATCH_SNAPSHOT"),
    ("OCX_PROJECT_FILE", "use FILE <ocx.toml or its directory> of ocx_project"),
    ("OCX_DEFAULT_PLATFORM", "use PLATFORM <platform> of ocx_package, with ROOT"),
    ("OCX_SIGSTORE_TRUSTED_ROOT", "the trusted_root key of a sigstore.<fulcio host> table"),
    ("OCX_SELF_UPDATE_VERSION", "use OCX_MODULE_UPDATE_VERSION"),
    ("OCX_SELF_UPDATE_URL", "use OCX_MODULE_UPDATE_URL"),
]


@case()
def removed_variables(t):
    t.fixture("basic")
    t.ocx = posix(t.dir / "missing" / "ocx")  # a refusal that names the variable came before the binary was resolved
    for name, fix in GONE_VARIABLES:
        for command in ('ocx_project(dev FILE "${PROJ}")', 'ocx_package(a PACKAGES x)', "ocx_policy()"):
            t.mk(command + "\n")
            t.conf(f"-D{name}=value")
            t.assert_refused(f"the CMake variable {name} is no longer read")
            t.assert_out(fix)
            t.assert_out(f"cmake -U{name}")
        # an empty -D, the opt-out of 0.4, is a definition too
        t.conf(f"-D{name}=")
        t.assert_refused(f"the CMake variable {name} is no longer read")
        # the environment of the build is the 0.5 form and passes
        t.env[name] = "from-the-environment"
        t.conf()
        t.assert_no_out("is no longer read")
        del t.env[name]


@case()
def removed_variable_cache_entry(t):
    # an entry that a 0.4 configure left in the build tree refuses until -U drops it
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    t.conf("-DOCX_FROZEN=ON")
    t.assert_refused("the CMake variable OCX_FROZEN is no longer read")
    t.conf(keep=True)
    t.assert_refused("the CMake variable OCX_FROZEN is no longer read")
    t.conf("-UOCX_FROZEN", keep=True)
    t.assert_ok()


# A 0.4 build tree holds the results of the old call as cache entries; SEED=ON writes them and stops.
SEED = (
    'if(SEED)\n  set(OCX_TOOLS_RUN "old cmd" CACHE INTERNAL "")\n  set(OCX_TOOLS_RUN_NINJA "old ninja" CACHE INTERNAL "")\n'
    '  set(OCX_TOOLS_PATHS "old" CACHE INTERNAL "")\n  set(OCX_TOOLS_ENV_FOO "old" CACHE INTERNAL "")\n'
    '  set(OCX_TOOLS_ENV_KEYS FOO CACHE INTERNAL "")\n  set(OCX_TOOLS_CONTENT "old" CACHE INTERNAL "")\n  return()\nendif()\n'
)
GONE_READS = [
    ("direct", 'message(STATUS "${OCX_TOOLS_RUN} jq")', "OCX_TOOLS_RUN"),
    ("per tool", 'message(STATUS "${OCX_TOOLS_RUN_NINJA}")', "OCX_TOOLS_RUN_NINJA"),
    ("paths", 'message(STATUS "${OCX_TOOLS_PATHS}")', "OCX_TOOLS_PATHS"),
    ("env key", 'message(STATUS "${OCX_TOOLS_ENV_FOO}")', "OCX_TOOLS_ENV_FOO"),
    ("env keys", 'foreach(k IN LISTS OCX_TOOLS_ENV_KEYS)\nendforeach()', "OCX_TOOLS_ENV_KEYS"),
    ("content", 'string(LENGTH "${OCX_TOOLS_CONTENT}" n)', "OCX_TOOLS_CONTENT"),
    ("if", "if(OCX_TOOLS_RUN)\nendif()", "OCX_TOOLS_RUN"),
    ("defined", "if(DEFINED OCX_TOOLS_RUN)\nendif()", "OCX_TOOLS_RUN"),
    ("function", 'function(f)\n  message(STATUS "${OCX_TOOLS_RUN}")\nendfunction()\nf()', "OCX_TOOLS_RUN"),
    ("macro", 'macro(m)\n  message(STATUS "${OCX_TOOLS_RUN}")\nendmacro()\nm()', "OCX_TOOLS_RUN"),
    ("custom command", "add_custom_target(c COMMAND ${OCX_TOOLS_RUN} ninja --version)", "OCX_TOOLS_RUN"),
    ("subdirectory", 'file(WRITE "${CMAKE_CURRENT_SOURCE_DIR}/sub/CMakeLists.txt" "message(STATUS \\"${OCX_TOOLS_RUN}\\")")\nadd_subdirectory(sub)', "OCX_TOOLS_RUN"),
    ("deferred", 'cmake_language(DEFER CALL message STATUS "${OCX_TOOLS_RUN}")', "OCX_TOOLS_RUN"),
]


@case()
def removed_results_cache_and_read(t):
    t.fixture("basic")
    for how, read, name in GONE_READS:
        t.mk(SEED + 'ocx_project(tools FILE "${PROJ}" TOOLS ninja)\n' + read + "\n")
        (t.dir / "src" / "sub").mkdir(exist_ok=True)
        t.conf("-DSEED=ON")
        t.assert_ok()
        t.conf("-DSEED=OFF", keep=True)
        t.assert_refused(f"{name} was removed in find_ocx 0.5")
        t.assert_out("use ${tools_EXEC} as the command prefix, as in ${tools_EXEC} <tool>, or ocx_get_exec(<out> tools) in another directory")
        if how == "direct":
            cache = (t.dir / "build" / "CMakeCache.txt").read_text(encoding="utf-8")
            t.expect("OCX_TOOLS_" not in cache, "a 0.4 result stays in CMakeCache.txt")
    # a fresh tree has no entry, and the read still fails; the new prefix is untouched
    t.mk('ocx_package(tools PACKAGES x)\nmessage(STATUS "${OCX_TOOLS_RUN}")\n')
    t.conf()
    t.assert_refused("OCX_TOOLS_RUN was removed in find_ocx 0.5")
    t.mk('ocx_project(tools FILE "${PROJ}" TOOLS ninja)\nmessage(STATUS "${OCX_TOOLS_RUN_NINJA}")\n')
    t.conf()
    t.assert_refused("OCX_TOOLS_RUN_NINJA was removed in find_ocx 0.5")
    t.mk('ocx_project(tools FILE "${PROJ}")\nmessage(STATUS "NEW:${tools_EXEC}")\n')
    t.conf()
    t.assert_ok()
    t.assert_out("NEW:")
    # the same watch in a cmake -P script
    script = t.write("s.cmake", f'include("{t.module}")\nocx_project(tools FILE "${{PROJ}}")\nmessage(STATUS "${{OCX_TOOLS_RUN}}")\n')
    t.run_script(script)
    t.assert_refused("OCX_TOOLS_RUN was removed in find_ocx 0.5")


@case()
def removed_names_documented_stay(t):
    # No name that 0.5 documents is in a list of removed names, and a call with every 0.5 keyword and variable passes.
    text = Path(t.module).read_text(encoding="utf-8")
    documented = set(re.findall(r"^\.\. variable:: (\w+)$", text, re.M))
    signatures = " ".join(re.findall(r"^    (ocx_(?:project|package|policy|bootstrap)\(.*?\))\n    :target:", text, re.M | re.S))
    keywords = set(re.findall(r"\b[A-Z][A-Z_]+\b", signatures))
    gone_variables = set(re.findall(r'^  "(OCX_\w+)\|', text, re.M))
    gone_keywords = set(re.findall(r'^  "[\w,]+\|([A-Z_]+)\|', text, re.M))
    t.expect(len(gone_variables) >= 17 and len(gone_keywords) >= 13, "the lists of removed names were not found in ocx.cmake")
    t.expect(len(documented) > 20 and "ROOT" in keywords, "the documented names were not found in ocx.cmake")
    t.expect(not documented & gone_variables, f"a documented variable is refused: {sorted(documented & gone_variables)}")
    kept = keywords - {"FILE", "GROUPS", "TOOLS", "TARGETS", "LAZY_MODE", "EXEC_OPTIONS", "PACKAGES", "ROOT", "PLATFORM", "ALLOW_UNVERIFIED", "ALLOW_YANKED", "VERSION", "TRIPLE", "FORCE"}
    t.expect(not kept, f"a documented keyword is unknown to this test: {sorted(kept)}")
    t.expect(not keywords & gone_keywords - {"PLATFORM"}, f"a documented keyword is refused: {sorted(keywords & gone_keywords)}")
    t.expect("ocx_package|PLATFORM|" not in text and "ocx_project,ocx_package|PLATFORM|" not in text, "PLATFORM is refused for ocx_package")
    t.fixture("basic")
    t.mk(
        'set(OCX_NO_CONSENT 1)\nset(OCX_NO_UPDATE_CHECK 1)\nset(OCX_SELF_UPDATE manual)\nset(OCX_NO_CONFIG_REFRESH 1)\n'
        'set(OCX_ARGS --offline)\nset(OCX_EXTRA_CA_CERTS "")\nset(OCX_BOOTSTRAP OFF)\nset(OCX_INSTALL_VERSION 0.7.0)\n'
        'ocx_policy(ALLOW_UNVERIFIED ALLOW_YANKED)\n'
        'ocx_project(a FILE "${PROJ}" GROUPS extra TOOLS actionlint LAZY_MODE always EXEC_OPTIONS --clean)\n'
        'ocx_package(b PACKAGES x LAZY_MODE never EXEC_OPTIONS --clean)\n'
    )
    t.conf()
    t.assert_ok()
    t.assert_no_out("was removed")


# --- the cache --------------------------------------------------------------------------------------------


@case(needs="warm")
def cache_clean(t):
    t.fixture("basic")
    t.env.update(OCX_FAKE_TOKEN="tok-77812", ID=ninja(t))
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS)\nocx_package(Pk PACKAGES "$ENV{ID}" TARGETS ROOT)\n')
    t.conf()
    t.assert_ok()
    cache = (t.dir / "build" / "CMakeCache.txt").read_text(encoding="utf-8")
    lines = cache.splitlines()
    t.expect(any(line.startswith("Pk_ROOT:PATH=") for line in lines), "no Pk_ROOT entry")
    # every entry that names the store is the one <name>_ROOT
    named = [line for line in lines if str(t.ocx_home) in line and not line.startswith("Pk_ROOT:PATH=")]
    t.expect(not named, f"the store path is cached elsewhere: {named[:1]}")
    # the generator program is the harness's own -D; nothing the module resolved is cached
    resolved = [line for line in lines if re.search(r"_EXEC:|IMPORTED_LOCATION|ninja|toolchain", line) and not line.startswith("CMAKE_MAKE_PROGRAM")]
    t.expect(not resolved, f"a resolved value is in CMakeCache.txt: {resolved[:2]}")
    t.expect(not t.tree_contains(t.dir / "build", "tok-77812"), "an environment value is in the build tree")


# --- a report with unknown properties, unknown row kinds and empty arrays ---------------------------------


def fake_env(t, report):
    """`env` prints that file; every other call goes to the canary."""
    t.wrap(on=[("* env*", t.answer(out_file=report))])


@case(needs="fake")
def targets_tolerant_report(t):
    t.fixture("basic")
    tools, shimdir = t.dir / "tools", t.dir / "shimdir"
    tools.mkdir()
    shimdir.mkdir()
    t.fake("tools/mytool", stdout="mytool-ran\n")
    t.fake("shimdir/mytool", stdout="mytool-ran\n")
    report = t.dir / "report.json"

    def write_report(pkg_dir, other_dir, advisories="[]"):
        report.write_text(
            '{"schema_version":2,"future":{"a":1},"items":[\n'
            f' {{"key":"Path","value":"{pkg_dir}","kind":"path","package":"x/y:1@sha256:00","separator":":","extra":[1,2]}},\n'
            ' {"key":"SOMETHING","value":"v","kind":"a_kind_from_the_future","package":"x/y:1@sha256:00"},\n'
            f' {{"key":"PATH","value":"{other_dir}","kind":"path"}},\n'
            ' {"kind":"no_key_at_all"}],\n'
            ' "binaries":[{"name":"mytool","package":"x/y:1@sha256:00","note":"n"},{"name":"missing-tool","package":"x/y:1@sha256:00"}],\n'
            ' "entrypoints":[],"integrations":[{"unknown":true}],"advisories":' + advisories + "}\n",
            encoding="utf-8",
        )

    write_report(posix(tools), posix(t.dir / "not-there"))
    fake_env(t, posix(report))
    t.allowed_warnings.append("targets are shims")
    t.mk(
        'ocx_project(dev FILE "${PROJ}" TARGETS)\nforeach(t dev::mytool dev::missing-tool)\n  if(TARGET ${t})\n    message(STATUS "EXISTS:${t}")\n  endif()\nendforeach()\n'
        "add_custom_target(go ALL COMMAND dev::mytool)\n"
    )
    t.conf()
    t.assert_ok()
    t.assert_out("EXISTS:dev::mytool")
    t.assert_no_out("EXISTS:dev::missing-tool")
    # a package-less PATH row that holds no target (an [env] PATH entry) is no shim: no warning
    t.assert_count("targets are shims", 0)
    t.build()
    t.assert_in(t.bout, "mytool-ran")
    # asking for a name the rows cannot locate is a refusal
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS TOOLS missing-tool)\n')
    t.conf()
    t.assert_refused("tool 'missing-tool' of dev was not found in the reported PATH rows")
    # a target found in a package-less row is a shim directory: the one warning
    write_report(posix(t.dir / "pkgdir"), posix(shimdir))
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS)\n')
    t.conf()
    t.assert_ok()
    t.assert_count("targets are shims", 1)
    # the report of the first configure again, with one advisory: a deferred package is a shim, the one warning
    write_report(posix(tools), posix(t.dir / "not-there"), advisories='[{"package":"x/y:1@sha256:00","note":"deferred"}]')
    t.conf()
    t.assert_ok()
    t.assert_count("targets are shims", 1)


@case(needs="fake")
def targets_empty_report(t):
    t.fixture("basic")
    report = t.write("report.json", '{"schema_version":2,"items":[],"binaries":[],"entrypoints":[],"integrations":[],"advisories":[]}')
    fake_env(t, report)
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS)\nget_property(ts DIRECTORY PROPERTY IMPORTED_TARGETS)\nmessage(STATUS "TARGETS:[${ts}]")\n')
    t.conf()
    t.assert_ok()
    t.assert_out("TARGETS:[ocx::ocx]")
    t.assert_no_out("targets are shims")
    t.write("report.json", '{"schema_version":2}')
    t.conf()
    t.assert_refused("ocx printed no EnvVars report")


@case(needs="fake")
def report_row_semicolon(t):
    # a row with ';' would split into extra search directories
    t.fixture("basic")
    for key in ("PATH", "CMAKE_PREFIX_PATH"):
        report = t.write(
            "report.json",
            '{"schema_version":2,"items":[{"key":"%s","kind":"path","value":"/a;/b"}],"binaries":[],"entrypoints":[],"integrations":[],"advisories":[]}' % key,
        )
        fake_env(t, report)
        t.mk('ocx_project(dev FILE "${PROJ}" TARGETS)\n')
        t.conf()
        t.assert_refused(f"a {key} row of the ocx report contains a semicolon: /a;/b")


# --- review round: each case names the finding it covers --------------------------------------------------


@case()
def status_not_a_report(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    t.conf("-DOCX_ARGS=--quiet")
    t.assert_refused("ocx printed no status report")
    # a stale lock must not slip through behind --quiet
    stale(t)
    t.conf("-DOCX_ARGS=--quiet")
    t.assert_refused("ocx printed no status report")


@case(needs="fake")
def status_not_json(t):
    t.fixture("basic")
    t.wrap(on=[("* status*", t.answer("not json\n"))])
    t.mk('ocx_project(dev FILE "${PROJ}" GROUPS extra TOOLS actionlint)\n')
    t.conf()
    t.assert_refused("ocx printed no status report")
    t.assert_no_out("known groups")


@case(needs="fake")
def status_unknown_lock_state(t):
    t.fixture("basic")
    t.wrap(on=[("* status*", t.answer('{"lock":{"current":"corrupt"},"groups":{}}\n'))])
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("has no usable ocx.lock")
    t.assert_out("Fix: run: ocx --project")


@case(needs="fake")
def defaults_environment(t):
    t.fixture("basic")
    t.env.update(OCX_SELF_UPDATE="notify", OCX_NO_CONSENT="0", OCX_NO_UPDATE_CHECK="0")
    t.mk('ocx_project(dev FILE "${PROJ}")\nshow(dev)\n')
    t.wrap(envlog=True)
    t.conf()
    t.assert_ok()
    # the three the environment names are left alone; the fourth stays a default
    t.assert_elems(
        "dev",
        [t.cmd_of(), "-E", "env", f"OCX_BINARY_PIN={t.ocx}", "OCX_NO_PROJECT=1", "OCX_NO_CONFIG_REFRESH=1", "--unset=OCX_NO_VERIFY", "--unset=OCX_ALLOW_YANKED", "--", t.ocx,
         "--project", f"{t.prj}/ocx.toml", "exec", "--"],
    )
    env = t.env_of(r" status$")
    t.expect("OCX_SELF_UPDATE=notify" in env and "OCX_NO_CONSENT=0" in env, f"status call env lacks the caller's values: {env}")
    # a CMake variable still wins over the environment
    t.conf("-DOCX_SELF_UPDATE=manual")
    t.assert_in(t.out, "OCX_SELF_UPDATE=manual")


@case()
def no_project_only_for_project(t):
    t.env["ID1"] = ninja(t)
    t.mk('ocx_package(tools PACKAGES "$ENV{ID1}")\nshow(tools)\n')
    t.conf()
    t.assert_ok()
    t.assert_no_out("OCX_NO_PROJECT")


@case(needs="warm")
def empty_keyword_lists(t):
    t.fixture("basic")
    t.env["ID1"] = ninja(t)
    t.mk(
        'set(none)\nocx_project(dev FILE "${PROJ}" GROUPS ${none} TOOLS ${none} EXEC_OPTIONS ${none} TARGETS)\n'
        'ocx_package(tools PACKAGES "$ENV{ID1}" TOOLS ${none} EXEC_OPTIONS ${none})\nshow(dev)\n'
        'if(NOT TARGET dev::ninja OR NOT TARGET dev::task)\n  message(FATAL_ERROR "an empty TOOLS filtered the targets")\nendif()\n'
    )
    t.conf()
    t.assert_ok()
    t.assert_elems("dev", [*t.head_elems(), "--project", f"{t.prj}/ocx.toml", "exec", "--"])
    for keyword in ("FILE", "LAZY_MODE"):
        t.mk(f"ocx_project(dev {keyword})\n")
        t.conf()
        t.assert_refused(f"missing value for {keyword}")
    t.mk('ocx_package(tools PACKAGES "$ENV{ID1}" PLATFORM)\n')
    t.conf()
    t.assert_refused("missing value for PLATFORM")


@case(needs="warm")
def targets_name_collision(t):
    t.fixture("basic")
    shutil.copytree(t.dir / "proj", t.dir / "proj2")
    (t.dir / "src" / "a").mkdir(parents=True)
    (t.dir / "src" / "b").mkdir(parents=True)
    t.env["PROJ2"] = t.p("proj2")
    t.mk("add_subdirectory(a)\nadd_subdirectory(b)\n")
    t.write("src/a/CMakeLists.txt", 'ocx_project(dev FILE "${PROJ}" TARGETS)\n')
    t.write("src/b/CMakeLists.txt", 'ocx_project(dev FILE "$ENV{PROJ2}" TARGETS)\n')
    t.conf()
    t.assert_refused(f"target dev::ninja is already bound to {t.prj}/")
    t.assert_out("Fix: use a distinct <name> for each project")
    # without TARGETS the exec form is per directory and two projects may share the name
    t.write("src/b/CMakeLists.txt", 'ocx_project(dev FILE "$ENV{PROJ2}")\n')
    t.conf()
    t.assert_ok()


@case(needs="warm+fake", server=True)
def calls_get_entries(t):
    t.fixture("basic")
    t.wrap(envlog=True)
    t.env.update(OCX_NO_VERIFY="1", OCX_ALLOW_YANKED="1", OCX_NO_PROJECT="0", OCX_QUIET="1", ID1=ninja(t))
    # a bundle of one real certificate (the fixture's), which the status, env and package env calls must forward
    pem = t.fx.ca
    t.env["CA"] = pem
    t.mk(
        'set_property(GLOBAL PROPERTY __OCX_EXTRA_CA_CERTS "$ENV{CA}")\nset(OCX_ARGS --offline)\nocx_project(dev FILE "${PROJ}" TARGETS)\n'
        'ocx_package(tools PACKAGES "$ENV{ID1}" TARGETS ROOT)\n'
    )
    t.conf()
    t.assert_ok()
    for call in (r" status$", r" env$", r" package env "):
        env = t.env_of(call)
        if not env:
            t.check(f"no logged call matching {call}")
            continue
        t.expect(f"OCX_BINARY_PIN={t.ocx}" in env, f"[{call}] no pin: {env}")
        t.expect(f"OCX_EXTRA_CA_CERTS={pem}" in env, f"[{call}] no CA bundle: {env}")
        t.expect("OCX_QUIET=0" in env, f"[{call}] OCX_QUIET is not 0: {env}")
        t.expect("OCX_NO_VERIFY" not in env and "OCX_ALLOW_YANKED" not in env, f"[{call}] ambient policy reached the call: {env}")
    t.expect("OCX_NO_PROJECT=1" in t.env_of(r" status$"), "status call lacks OCX_NO_PROJECT=1")
    t.expect("OCX_NO_PROJECT=1" in t.env_of(r" env$"), "env call lacks OCX_NO_PROJECT=1")
    # OCX_ARGS come first, before --format json
    for pattern in (r"^CALL: --offline --format json --project .* status$", r"^CALL: --offline --format json --project .* env$", r"^CALL: --offline --format json package env "):
        t.expect(t.log_count(pattern) >= 1, f"a call lacks the root flags first: {pattern}")
    # one package env call serves TARGETS and ROOT
    t.expect(t.log_count(r"^CALL: .*package env ") == 1, "expected one package env call")


@case(needs="warm+fake")
def calls_get_policy(t):
    t.fixture("basic")
    t.wrap(envlog=True)
    t.env.update(OCX_ALLOW_YANKED="1", ID1=ninja(t))
    t.mk('ocx_policy(ALLOW_UNVERIFIED)\nocx_project(dev FILE "${PROJ}" TARGETS)\nocx_package(tools PACKAGES "$ENV{ID1}" TARGETS)\n')
    t.conf()
    t.assert_ok()
    for call in (r" status$", r" env$", r" package env "):
        env = t.env_of(call)
        t.expect("OCX_NO_VERIFY=1" in env, f"[{call}] ALLOW_UNVERIFIED did not reach the call: {env}")
        t.expect("OCX_ALLOW_YANKED" not in env, f"[{call}] ambient OCX_ALLOW_YANKED reached the call: {env}")


@case(needs="warm")
def quiet_ambient(t):
    t.fixture("basic")
    stale(t)
    t.env["OCX_QUIET"] = "1"
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("is stale")
    t.fixture("basic")
    t.env["ID1"] = ninja(t)
    t.mk('ocx_package(tools PACKAGES "$ENV{ID1}" TARGETS)\nif(NOT TARGET tools::ninja)\n  message(FATAL_ERROR "no target")\nendif()\n')
    t.conf()
    t.assert_ok()


@case()
def prefix_package_default(t):
    t.env["ID1"] = ninja(t)
    t.mk('ocx_package(tools PACKAGES "$ENV{ID1}")\nshow(tools)\n')
    t.conf()
    t.assert_ok()
    t.assert_elems("tools", [*t.head_elems(package=True), "package", "exec", ninja(t), "--"])


@case(needs="cold+fake")
def package_targets_lazy(t):
    t.fixture("lazy")
    t.ocx_home = t.p("cold")
    t.wrap(envlog=True)
    t.allowed_warnings.append("targets are shims")
    t.env["ID1"] = ninja(t)
    t.mk('ocx_package(tools PACKAGES "$ENV{ID1}" TARGETS LAZY_MODE always)\nocx_project(dev FILE "${PROJ}" TARGETS LAZY_MODE never)\n')
    t.conf()
    t.assert_ok()
    t.expect(t.log_count(r"^CALL: .*package env --lazy-mode always ocx.sh") == 1, "the package env call lacks --lazy-mode always")
    t.expect(t.log_count(r"^CALL: .*--project .* env --lazy-mode never$") == 1, "the env call lacks --lazy-mode never")
    t.assert_count("targets are shims", 1)


@case(needs="cold+fake")
def status_per_file(t):
    t.fixture("basic")
    shutil.copytree(t.dir / "proj", t.dir / "proj2")
    t.wrap(log=True)
    t.env["PROJ2"] = t.p("proj2")
    t.mk('ocx_project(a FILE "${PROJ}")\nocx_project(b FILE "$ENV{PROJ2}")\nocx_project(c FILE "${PROJ}" GROUPS extra)\n')
    t.conf()
    t.assert_ok()
    t.expect(t.log_count(r" status$") == 2, f"expected one status call per file, got {t.log_count(r' status$')}")
    # the second file is the stale one: it is refused, not given the first file's report
    with open(t.dir / "proj2" / "ocx.toml", "a", encoding="utf-8", newline="\n") as handle:
        handle.write(LOCK_BLOCK)
    t.conf()
    t.assert_refused(f"the lock beside {t.p('proj2')}/ocx.toml is stale")
    # a group only the second file lacks
    shutil.rmtree(t.dir / "proj2")
    shutil.copytree(t.dir / "proj", t.dir / "proj2")
    toml = (t.dir / "proj2" / "ocx.toml").read_text(encoding="utf-8")
    (t.dir / "proj2" / "ocx.toml").write_text(toml.split("[group.extra")[0], encoding="utf-8", newline="\n")
    t.wrap(log=True)
    t.ocx = t.canary
    rc, out = t._run([t.canary, "--project", t.p("proj2"), "lock"])
    t.expect(rc == 0, f"ocx lock failed: {out[-200:]}")
    t.wrap(log=True)
    t.mk('ocx_project(a FILE "${PROJ}" GROUPS extra)\nocx_project(b FILE "$ENV{PROJ2}" GROUPS extra)\n')
    t.conf()
    t.assert_refused(f"group 'extra' is not in {t.p('proj2')}/ocx.toml")


@case()
def semi_source_dir_default_file(t):
    t.fixture("basic")
    semi = t.dir / "s;rc"
    semi.mkdir()
    for leaf in ("ocx.toml", "ocx.lock"):
        shutil.copy2(t.dir / "proj" / leaf, semi / leaf)
    t.write("s;rc/CMakeLists.txt", f'cmake_minimum_required(VERSION 3.25)\nproject(t LANGUAGES NONE)\ninclude("{t.module}")\nocx_project(dev)\n')
    t.conf(src=posix(semi))
    t.assert_refused("the project file contains a semicolon")


@case()
def semi_ca_and_command(t):
    t.fixture("basic")
    t.mk('set_property(GLOBAL PROPERTY __OCX_EXTRA_CA_CERTS "/a;b.pem")\nocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("the CA bundle contains a semicolon")
    t.mk('set(CMAKE_COMMAND "/x;y/cmake")\nocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("CMAKE_COMMAND contains a semicolon")


@case()
def semi_ocx_path(t):
    t.fixture("basic")
    t.ocx = t.copy_ocx(t.dir / "a;b" / ("ocx.exe" if WINDOWS else "ocx"))
    t.mk('ocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_fail()
    t.assert_out("contains a semicolon")


@case()
def package_bad_names(t):
    for body, text in (
        ("ocx_package(ocx PACKAGES x)", "'ocx' is not a usable name"),
        ('ocx_package("a b" PACKAGES x)', "'a b' is not a usable name"),
        ("ocx_package(a b PACKAGES x)", "expected exactly one name before the keywords, got: a;b"),
        ('ocx_package(tools PACKAGES "")', "is empty"),
        ("ocx_package(tools PACKAGES)", "missing value for PACKAGES"),
        ("ocx_package(1ab PACKAGES x)", "is not a usable name"),
    ):
        t.mk(body + "\n")
        t.conf()
        t.assert_refused(text)


@case(needs="fake")
def error_lock_slugs(t):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}")\n')

    def failing(slug, message="nothing to do with locks"):
        body = t.answer(
            '{"schema_version":2,"command":"status","exit_code":1,"error":{"kind":"x","detail":"%s","message":"%s","retryable":false,"context":{}}}' % (slug, message),
            "",
            1,
        )
        t.wrap(on=[("* status*", body)])

    for slug in ("lock_missing", "lock_stale"):
        failing(slug)
        t.conf()
        t.assert_refused(f"ocx status exited 1 ({slug})")
        t.assert_out(f"Fix: run: ocx --project {t.prj} lock")
    # the message is never read: a lock message with another slug gets the generic fix
    failing("other_slug", "lock_stale lock_missing the lock is stale")
    t.conf()
    t.assert_refused("ocx status exited 1 (other_slug)")
    t.assert_out("Fix: fix the cause ocx names above")
    t.assert_no_out(f"ocx --project {t.prj} lock")


@case(needs="fake")
def error_package_not_found(t):
    # the exit code and the slug decide the fix, never the message
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS)\n')
    body = t.answer(
        '{"schema_version":2,"command":"env","exit_code":79,"error":{"kind":"x","detail":"package_not_found","message":"nothing like a slug here","retryable":false,"context":{}}}',
        "",
        79,
    )
    t.wrap(on=[("* env*", body)])
    t.conf()
    t.assert_refused("ocx env exited 79 (package_not_found)")
    t.assert_out("Fix: check the package identifier, and when OCX_ARGS holds --offline, run ocx pull while online or drop --offline")


@case(needs="fake")
def error_timeout(t):
    t.fixture("basic")
    t.wrap(on=[("* status*", t.answer(sleep=30))])
    t.mk('set(__OCX_T_STATUS_TIMEOUT 1)\nocx_project(dev FILE "${PROJ}")\n')
    t.conf()
    t.assert_refused("ocx status did not finish: Process terminated due to timeout (limit 1 s)")
    t.assert_out("Fix: run the configure again")


@case(needs="fake")
def error_timeout_install_calls(t):
    # the long limit of `ocx env` and `ocx package env` (1800 s in the module) reaches the call
    t.fixture("basic")
    t.wrap(on=[("* env*", t.answer(sleep=30))])
    t.mk('set(__OCX_T_INSTALL_TIMEOUT 1)\nocx_project(dev FILE "${PROJ}" TARGETS)\n')
    t.conf()
    t.assert_refused("ocx env did not finish: Process terminated due to timeout (limit 1 s)")
    t.env["ID"] = ninja(t)
    t.mk('set(__OCX_T_INSTALL_TIMEOUT 1)\nocx_package(Foo PACKAGES "$ENV{ID}" ROOT)\n')
    t.conf()
    t.assert_refused("ocx package env did not finish: Process terminated due to timeout (limit 1 s)")


@case(needs="warm+fake")
def package_subdir_policy_exec(t):
    t.fixture("basic")
    t.wrap(envlog=True)
    (t.dir / "src" / "a").mkdir(parents=True)
    (t.dir / "src" / "b").mkdir(parents=True)
    t.env["ID1"] = ninja(t)
    t.mk("ocx_policy(ALLOW_UNVERIFIED)\nadd_subdirectory(a)\nadd_subdirectory(b)\n")
    t.write("src/a/CMakeLists.txt", 'ocx_package(tools PACKAGES "$ENV{ID1}" TARGETS ROOT EXEC_OPTIONS --clean)\nshow(tools)\n')
    t.write(
        "src/b/CMakeLists.txt",
        'ocx_get_exec(r tools)\nmessage(STATUS "SIBLING-LEN:[${r}]")\nget_property(viaprop GLOBAL PROPERTY OCX_EXEC_tools)\n'
        'if(NOT "${viaprop}" STREQUAL "${r}")\n  message(FATAL_ERROR "property differs")\nendif()\n',
    )
    t.conf()
    t.assert_ok()
    t.assert_out("E:tools|OCX_NO_VERIFY=1")
    t.assert_out("E:tools|--clean")
    t.assert_out(f"SIBLING-LEN:[{t.cmd_of()};-E;env;")
    t.expect(t.log_count(r"^CALL: .*package env ") == 1, "expected one package env call")
    t.expect(not any("package env" in line and "--clean" in line for line in t.log_lines()), "EXEC_OPTIONS reached package env")


@case()
def policy_bad_args(t):
    t.mk("ocx_policy(BOGUS)\n")
    t.conf()
    t.assert_refused("ocx_policy: unexpected arguments: BOGUS")


# --- ROOT and target edges ----------------------------------------------------------------------------------


@case(needs="fake")
def root_edges(t):
    t.fixture("basic")
    for name in ("p1/bin", "p2", "pfx", "shim"):
        (t.dir / name).mkdir(parents=True)
    d = t.p
    report = t.dir / "report.json"

    def write(prefix):
        report.write_text(
            '{"schema_version":2,"items":[\n'
            f' {{"key":"PATH","value":"{d("shim")}","kind":"path"}},\n'
            f' {{"key":"PATH","value":"{d("p1/bin")}","kind":"path","package":"x/y:1@sha256:00"}},\n'
            f' {{"key":"PATH","value":"{d("p2")}/","kind":"path","package":"x/y:1@sha256:00"}},\n'
            f' {{"key":"PATH","value":"{d("p1/bin")}/","kind":"path","package":"x/y:1@sha256:00"}},\n'
            f' {{"key":"CMAKE_PREFIX_PATH","value":"{prefix}","kind":"path","package":"x/y:1@sha256:00"}}],\n'
            ' "binaries":[],"entrypoints":[],"integrations":[],"advisories":[]}\n',
            encoding="utf-8",
        )

    write(d("pfx"))
    fake_env(t, posix(report))
    t.mk('ocx_package(Foo PACKAGES x/y:1 ROOT)\nmessage(STATUS "ROOT:$CACHE{Foo_ROOT}")\n')
    t.conf()
    t.assert_ok()
    got = re.search(r"(?m)^-- ROOT:(.*)$", t.out)
    t.expect(bool(got) and got.group(1) == f"{d('pfx')};{d('p1')};{d('p2')}", f"ROOT is {got.group(1) if got else None}")
    # a CMAKE_PREFIX_PATH row that does not exist is refused
    write(d("nope"))
    t.conf()
    t.assert_refused(f"the CMAKE_PREFIX_PATH row {d('nope')} does not exist")
    # no package row and no prefix row: nothing to search
    report.write_text('{"schema_version":2,"items":[{"key":"PATH","value":"%s","kind":"path"}],"binaries":[],"entrypoints":[]}' % d("shim"), encoding="utf-8")
    t.conf()
    t.assert_refused("ocx reported no prefix for the package")


@case(needs="fake")
def targets_isolation(t):
    t.fixture("basic")
    tools, other = t.dir / "tools", t.dir / "other"
    decoy = t.dir / "root" / tools.relative_to(tools.anchor)  # where a find root re-roots the reported row
    for directory in (tools, other, decoy, t.dir / "bin"):
        directory.mkdir(parents=True, exist_ok=True)
    for directory in (tools, t.dir / "bin", decoy):
        t.fake(f"{posix(directory.relative_to(t.dir))}/mytool", stdout=f"{directory}\n")
    t.fake("bin/pathonly")
    t.fake("tools/other")
    t.fake("tools/bad name")
    pkg = "x/y:1@sha256:00"
    report = t.write(
        "report.json",
        '{"schema_version":2,"items":[{"key":"PATH","value":"%s","kind":"path","package":"%s"}],\n' % (posix(tools), pkg)
        + ' "binaries":[{"name":"mytool","package":"%s"},{"name":"mytool","package":"%s"},{"name":"bad name","package":"%s"},{"name":"pathonly","package":"%s"}],\n' % ((pkg,) * 4)
        + ' "entrypoints":[{"name":"mytool","package":"%s"}],"advisories":[]}' % pkg,
    )
    fake_env(t, report)
    body = (
        'ocx_project(dev FILE "${PROJ}" TARGETS)\nget_target_property(loc dev::mytool IMPORTED_LOCATION)\nmessage(STATUS "LOC:${loc}")\n'
        'if(TARGET dev::pathonly)\n  message(FATAL_ERROR "a tool from the default PATH became a target")\nendif()\n'
        'if(TARGET "dev::bad name")\n  message(FATAL_ERROR "a target with a space")\nendif()\n'
    )
    t.allowed_warnings.append("targets are shims")
    t.mk(body)
    t.conf()
    t.assert_ok()
    t.assert_out(f"LOC:{posix(tools)}/mytool{SUFFIX}")
    # a find root must not re-root the reported rows (the decoy sits below it)
    t.mk("set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM ONLY)\n" + body)
    t.conf(f"-DCMAKE_FIND_ROOT_PATH={posix(t.dir / 'root')}")
    t.assert_ok()
    t.assert_out(f"LOC:{posix(tools)}/mytool{SUFFIX}")
    # a name that is no reported binary is refused even when the file is in a PATH row
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS TOOLS other)\n')
    t.conf()
    t.assert_refused("tool 'other' of dev was not found in the reported PATH rows")
    t.mk('ocx_project(dev FILE "${PROJ}" TARGETS TOOLS "bad name")\n')
    t.conf()
    t.assert_refused("tool 'bad name' cannot be a target name")


# --- the exec form through the generators and a path with a space -------------------------------------------------


def go_version(t, generator, *build_args):
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}")\nadd_custom_target(go ALL COMMAND ${dev_EXEC} ninja --version VERBATIM)\n')
    t.conf(generator=generator)
    t.assert_ok()
    t.build(*build_args)
    t.expect(t.brc == 0, f"{generator} build failed: {t.berr[-300:]} {t.bout[-300:]}")
    t.assert_in(t.bout, "1.13.2")


@case(needs="warm")
def exec_form_ninja(t):
    go_version(t, "Ninja")


# The platform's other generator: Makefiles where make exists, a Visual Studio on Windows (the newest the CMake
# binary and the runner both know), where none is a skip, not a pass.
@case(needs="warm")
def exec_form_other_generator(t):
    if not WINDOWS:
        if shutil.which("make") is None:
            raise Skip("no make program on PATH")
        go_version(t, "Unix Makefiles")
        return
    t.fixture("basic")
    t.mk('ocx_project(dev FILE "${PROJ}")\nadd_custom_target(go ALL COMMAND ${dev_EXEC} ninja --version VERBATIM)\n')
    for generator in ("Visual Studio 18 2026", "Visual Studio 17 2022"):
        t.conf(generator=generator)
        if t.rc == 0:
            t.build("--config", "Debug")
            t.expect(t.brc == 0, f"{generator} build failed: {t.berr[-300:]} {t.bout[-300:]}")
            t.assert_in(t.bout, "1.13.2")
            return
    raise Skip("no Visual Studio generator that this CMake binary and this runner both know: " + " ".join(t.out.split())[-160:])


@case(needs="warm")
def project_path_with_space(t):
    t.fixture("basic")
    spaced = t.dir / "my project dir" / "proj"
    spaced.parent.mkdir()
    shutil.copytree(t.dir / "proj", spaced)
    t.env["SPACED"] = posix(spaced)
    t.mk(
        'enable_testing()\nocx_project(dev FILE "$ENV{SPACED}")\nshow(dev)\n'
        'add_custom_target(go ALL COMMAND ${dev_EXEC} ninja --version VERBATIM)\n'
        "add_test(NAME ver COMMAND ${dev_EXEC} ninja --version)\n"
    )
    t.conf()
    t.assert_ok()
    t.assert_out(f"E:dev|{posix(spaced)}/ocx.toml")
    t.build()
    t.expect(t.brc == 0, f"build failed: {t.berr[-300:]}")
    t.assert_in(t.bout, "1.13.2")
    t.ctest()
    t.assert_ok()
    t.assert_out("100% tests passed")


# A path that is a shell, a cmd and a Ninja command line at once: the exec form must reach ocx as exact
# argv in the build step and in ctest, and run nothing the name spells.
SPECIAL_NAME = "s '$x' (y) {z} [w]" if WINDOWS else "s $(touch PWNED) `touch PWNED2` $$x \"q\" 'q' %PATH% !x &<>"


@case(needs="warm")
def project_path_special_characters(t):
    t.fixture("basic")
    special = t.dir / SPECIAL_NAME / "proj"
    special.parent.mkdir()
    shutil.copytree(t.dir / "proj", special)
    t.env["SPECIAL"] = posix(special)
    t.mk(
        'enable_testing()\nocx_project(dev FILE "$ENV{SPECIAL}")\nshow(dev)\n'
        'add_custom_target(go ALL COMMAND ${dev_EXEC} ninja --version VERBATIM)\n'
        "add_test(NAME ver COMMAND ${dev_EXEC} ninja --version)\n"
    )
    t.conf()
    t.assert_ok()
    t.assert_out(f"E:dev|{posix(special)}/ocx.toml")
    t.build()
    t.expect(t.brc == 0, f"build failed: {t.berr[-300:]}")
    t.assert_in(t.bout, "1.13.2")
    t.ctest()
    t.assert_ok()
    t.assert_out("100% tests passed")
    stray = [p.name for p in t.dir.rglob("PWNED*")]
    t.expect(not stray, f"the path ran a command: {stray}")


@case(once=True)
def module_never_sets_up_ocx(t):
    # SDK-PROV-01: no `ocx self setup`, no PATH write, no profile edit; comments and the rst block do not count
    text = Path(t.module).read_text(encoding="utf-8")
    code = re.sub(r"(?s)#\[=*\[.*?\]=*\]", "", text)
    code = re.sub(r"(?m)^\s*#.*$", "", code)
    for what, pattern in (
        ("ocx self setup", r"\bself\s+setup\b"),
        ("a PATH write", r"set\(\s*ENV\{PATH\}"),
        ("a profile edit", r"\.(bashrc|zshrc|profile|bash_profile)\b|PowerShell_profile|config\.fish"),
    ):
        t.expect(re.search(pattern, code) is None, f"ocx.cmake holds {what}")


@case(needs="warm")
def module_included_in_one_scope_used_in_another(t):
    # include(ocx) runs once, in the scope of its first include: every command must work from a sibling directory
    t.fixture("basic")
    t.env["ID"] = ninja(t)
    t.plain("cmake_minimum_required(VERSION 3.25)\nproject(t LANGUAGES NONE)\nadd_subdirectory(a)\nadd_subdirectory(b)\n")
    t.write("src/a/CMakeLists.txt", f'include("{t.module}")\n')
    t.write(
        "src/b/CMakeLists.txt",
        'ocx_project(dev FILE "${PROJ}")\nocx_package(Foo PACKAGES "$ENV{ID}" ROOT)\nmessage(STATUS "SIBLING|${dev_EXEC}")\n'
        'set(OCX_FROZEN ON)\nocx_project(again FILE "${PROJ}")\n',
    )
    t.conf()
    t.assert_refused("the CMake variable OCX_FROZEN is no longer read")
    t.assert_out("SIBLING|")
