# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""Findocx.cmake through find_package(), the way a consumer loads it (CMK-TEST-05).

Added with the rewrite: the scratch suite had no find module. Each project run finds ocx at the
top directory and again from a subdirectory (TOP and SUB lines), which is the second load.
"""

import re
from pathlib import Path

from harness import EXE, REPO, case, posix

FIND_PROJECT = posix(REPO / "tests" / "projects" / "findpkg")
FIND_SCRIPT = posix(REPO / "tests" / "projects" / "findpkg.cmake")
MODULE_DIR = posix(REPO)
BELOW_FLOOR = "ocx 0.6.6 is below 0.7.0, the oldest ocx this module drives"


def find(t, *args, module_dir=MODULE_DIR):
    t.configure(f"-DOCX_MODULE_DIR={module_dir}", *args, project=FIND_PROJECT)


def line(t, prefix):
    match = re.search(rf"{prefix} found=(\S*) exe=(\S*) version=(\S*) full=(\S*) source=(\S*) target=(\S*)", t.out)
    t.expect(match is not None, f"no {prefix} line in the output")
    return match.groups() if match else ("",) * 6


def assert_cmake_error(t, text):
    """A negative test: non-zero exit, a CMake Error header and the text, together."""
    t.assert_fail()
    t.expect(re.search(r"CMake Error", t.out) is not None, "no 'CMake Error' header in the output")
    t.assert_out(text)


@case()
def find_path_from_two_directories(t):
    link = t.link_ocx("bin")
    find(t)
    t.assert_ok()
    for prefix in ("TOP", "SUB"):
        found, exe, version, full, source, target = line(t, prefix)
        t.expect(found == "TRUE", f"{prefix}: ocx_FOUND is {found}")
        t.expect(exe == link, f"{prefix}: ocx_EXECUTABLE is {exe}")
        t.expect(version == t.canary_core, f"{prefix}: ocx_VERSION is {version}")
        t.expect(full == t.canary_full, f"{prefix}: ocx_VERSION_FULL is {full}")
        t.expect(source == "path", f"{prefix}: ocx_SOURCE is {source}")
        t.expect(target == link, f"{prefix}: ocx::ocx points at {target}")
    t.assert_out("global=TRUE")


@case()
def find_explicit_executable(t):
    find(t, f"-DOCX_EXECUTABLE={t.canary}")
    t.assert_ok()
    for prefix in ("TOP", "SUB"):
        found, exe, _, _, source, _ = line(t, prefix)
        t.expect((found, exe, source) == ("TRUE", t.canary, "explicit"), f"{prefix}: {found} {exe} {source}")


@case()
def find_exact_version_of_a_prerelease(t):
    # the binary is 0.7.0-canary+...; ocx_VERSION is the core, so an exact request for 0.7.0 holds
    t.link_ocx("bin")
    find(t, "-DFIND_ARGS=0.7.0;EXACT;REQUIRED")
    t.assert_ok()
    t.assert_out(f"version={t.canary_core} full={t.canary_full}")


@case()
def find_version_too_high(t):
    t.link_ocx("bin")
    find(t, "-DFIND_ARGS=9.0;REQUIRED")
    assert_cmake_error(t, "Could NOT find ocx")
    t.assert_out("Found unsuitable version")


@case()
def find_version_too_high_plain_leaves_no_result(t):
    t.link_ocx("bin")
    find(t, "-DFIND_ARGS=9.0", "-DSEED_STALE=ON")
    t.assert_ok()
    for prefix in ("TOP", "SUB"):
        found, exe, version, full, source, target = line(t, prefix)
        t.expect(found == "FALSE", f"{prefix}: ocx_FOUND is {found}")
        t.expect((exe, version, full, source, target) == ("",) * 5, f"{prefix}: a result is set: {exe} {version} {full} {source} {target}")


@case()
def find_not_found_clears_stale_results(t):
    t.path = []
    find(t, "-DFIND_ARGS=0.7", "-DSEED_STALE=ON")
    t.assert_ok()
    found, exe, version, full, source, _ = line(t, "TOP")
    t.expect(found == "FALSE" and (exe, version, full, source) == ("",) * 4, f"stale result survived: {exe} {version} {full} {source}")


@case()
def find_cache_entry_is_not_a_result(t):
    # a -D or a stale cache entry must not stand in for a handshaked binary
    t.path = []
    bogus = t.dir / ("notocx" + EXE.removeprefix("ocx"))
    bogus.write_text("not ocx\n", encoding="ascii")
    find(t, f"-Docx_EXECUTABLE={posix(bogus)}", "-DFIND_ARGS=0.7;REQUIRED")
    assert_cmake_error(t, "Could NOT find ocx")
    t.assert_out("find_ocx: no usable ocx found")
    find(t, f"-Docx_EXECUTABLE={posix(bogus)}", "-DFIND_ARGS=0.7")
    t.assert_ok()
    found, exe, *_ = line(t, "TOP")
    t.expect(found == "FALSE" and exe == "", f"the cache entry became the result: {found} {exe}")


@case()
def find_not_found_required_fails(t):
    t.path = []
    find(t, "-DFIND_ARGS=0.7;REQUIRED")
    assert_cmake_error(t, "Could NOT find ocx")
    t.assert_out("find_ocx: no usable ocx found, nothing on PATH or in the cache")


@case(server=True)
def find_not_found_plain_and_quiet_do_not_fail(t):
    t.path = []
    for args, loud in (("0.7", True), ("0.7;QUIET", False)):
        find(t, f"-DFIND_ARGS={args}", f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", f"-DOCX_INSTALL_DIST_URL={t.fx.mf('m-good')}")
        t.assert_ok()
        found, exe, version, _, source, target = line(t, "TOP")
        t.expect(found == "FALSE", f"ocx_FOUND is {found}")
        t.expect((exe, version, source, target) == ("", "", "", ""), "a result is set for a package that is not found")
        t.expect(("Could NOT find ocx" in t.out) == loud, "the not-found message does not match QUIET")
    t.assert_no_reqs()  # nothing downloaded without permission
    t.expect(not Path(t.cache).exists(), "the cache was touched")


@case(server=True)
def find_bootstrap_on_permits_the_download(t):
    t.path = []
    find(t, "-DOCX_BOOTSTRAP=ON", *t.dl("m-good"))
    t.assert_ok()
    for prefix in ("TOP", "SUB"):
        found, exe, _, _, source, _ = line(t, prefix)
        t.expect((found, exe, source) == ("TRUE", t.cached_bin(), "download"), f"{prefix}: {found} {exe} {source}")


@case()
def find_bootstrap_off_forbids_the_download(t):
    t.path = []
    find(t, "-DOCX_BOOTSTRAP=OFF", "-DFIND_ARGS=0.7")
    t.assert_ok()
    t.assert_out("find_ocx: no usable ocx found")


@case()
def find_rejected_explicit_executable_stays_fatal(t):
    t.link_ocx("bin")
    find(t, f"-DOCX_EXECUTABLE={t.previous}", "-DFIND_ARGS=0.7;QUIET")
    t.assert_refused(f"OCX_EXECUTABLE={t.previous} was rejected: ocx 0.6.8 is below 0.7.0")


@case()
def find_rejected_binary_pair_stays_fatal(t):
    find(t, f"-DOCX_INSTALL_BINARY={t.canary}", f"-DOCX_INSTALL_BINARY_SHA256={'0' * 64}", "-DFIND_ARGS=0.7;QUIET")
    t.assert_refused(f"sha256 of {t.canary} is {t.sha(t.canary)}")


@case()
def find_rejected_inherited_pin_stays_fatal(t):
    t.link_ocx("bin")
    t.env["OCX_BINARY_PIN"] = t.previous
    find(t, "-DFIND_ARGS=0.7;QUIET")
    t.assert_refused("inherited from an outer ocx")


@case()
def find_script_mode(t):
    link = t.link_ocx("bin")
    t.script(f"-DOCX_MODULE_DIR={MODULE_DIR}", file=FIND_SCRIPT)
    t.assert_ok()
    t.assert_out(f"SCRIPT found=TRUE exe={link} version={t.canary_core} source=path")


@case()
def find_script_mode_not_found(t):
    t.path = []
    t.script(f"-DOCX_MODULE_DIR={MODULE_DIR}", file=FIND_SCRIPT)
    assert_cmake_error(t, "Could NOT find ocx")
    t.assert_out("find_ocx: no usable ocx found")


@case()
def find_include_by_module_path(t):
    # include(ocx) the way a consumer writes it: by name through CMAKE_MODULE_PATH (CMK-TEST-05)
    link = t.link_ocx("bin")
    t.configure(f"-DCMAKE_MODULE_PATH={MODULE_DIR}", module="ocx")
    t.assert_result(link, "path")
    t.assert_out(f"version={t.canary_core} full={t.canary_full}")
