# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""Discovery rows 1 to 5, the handshake, OCX_INSTALL_VERSION, OCX_BOOTSTRAP and the results.

Case names are the names of the scratch suite these were ported from (tests/PORT.md).
"""

import json
import os
import re
import shutil
from pathlib import Path

from harness import EXE, MACOS, WINDOWS, case, posix

PREVIOUS_REASON = "ocx 0.6.8 is below 0.7.0"
BELOW_FLOOR = "ocx 0.6.6 is below 0.7.0, the oldest ocx this module drives"


def pair(t, binary=None, sha=None):
    """The -D arguments of discovery row 2."""
    binary = binary or t.canary
    return [f"-DOCX_INSTALL_BINARY={binary}", f"-DOCX_INSTALL_BINARY_SHA256={sha or t.sha(binary)}"]


def canary_doc(t):
    return json.loads(t.cfg.canary_json())


def fake_json(t, rel, doc):
    return t.fake(rel, stdout=json.dumps(doc, indent=2) + "\n")


def append_junk(path):
    with open(path, "ab") as handle:
        handle.write(b"junk\n")


# --- row 1: OCX_EXECUTABLE ---------------------------------------------------


@case()
def row1_variable(t):
    t.configure(f"-DOCX_EXECUTABLE={t.canary}")
    t.assert_result(t.canary, "explicit")
    t.assert_out(f"version={t.canary_core} full={t.canary_full}")


@case()
def row1_environment(t):
    t.env["OCX_EXECUTABLE"] = t.canary
    t.configure()
    t.assert_result(t.canary, "explicit")


@case()
def row1_variable_wins(t):
    t.env["OCX_EXECUTABLE"] = t.previous
    t.configure(f"-DOCX_EXECUTABLE={t.canary}")
    t.assert_result(t.canary, "explicit")


@case()
def row1_rejects_previous(t):
    t.configure(f"-DOCX_EXECUTABLE={t.previous}")
    t.assert_refused(f"OCX_EXECUTABLE={t.previous} was rejected: {PREVIOUS_REASON}")
    t.assert_out("cmake -UOCX_EXECUTABLE")


@case()
def row1_rejects_missing(t):
    missing = t.p("nope", EXE)
    t.configure(f"-DOCX_EXECUTABLE={missing}")
    t.assert_refused(f"OCX_EXECUTABLE={missing} was rejected: does not exist")
    t.assert_out("cmake -UOCX_EXECUTABLE")


@case()
def row1_rejects_cmd(t):
    script = t.write("ocx.cmd", "@echo off\n")
    t.configure(f"-DOCX_EXECUTABLE={script}")
    t.assert_refused(f"OCX_EXECUTABLE={script} was rejected: is a .cmd script")
    t.assert_out("cmake -UOCX_EXECUTABLE")


@case()
def row1_rejects_bat(t):
    script = t.write("ocx.BAT", "@echo off\n")
    t.configure(f"-DOCX_EXECUTABLE={script}")
    t.assert_refused("is a .bat script")


@case()
def row1_rejects_relative(t):
    t.configure("-DOCX_EXECUTABLE=ocx")
    t.assert_refused("OCX_EXECUTABLE=ocx was rejected: is not an absolute path")


@case()
def row1_empty_is_unset(t):
    t.env["OCX_EXECUTABLE"] = t.previous
    link = t.link_ocx("bin")
    t.configure("-DOCX_EXECUTABLE=")
    t.assert_result(link, "path")


# --- row 1 reasons: what a candidate can do wrong ----------------------------


@case()
def reason_did_not_run(t):
    # A shebang to a missing interpreter on POSIX; a file that is no program on Windows.
    if WINDOWS:
        broken = t.write("fake.exe", "this is not a program\n")
    else:
        broken = t.write("fake", "#!/nonexistent/interp\n", mode=0o755)
    t.configure(f"-DOCX_EXECUTABLE={broken}")
    t.assert_refused("was rejected: did not run")


@case(needs="fake")
def reason_exit(t):
    fake = t.fake("fake", code=3)
    t.configure(f"-DOCX_EXECUTABLE={fake}")
    t.assert_refused("was rejected: exit 3")


@case(needs="fake")
def reason_not_json(t):
    fake = t.fake("fake", stdout="hello\n")
    t.configure(f"-DOCX_EXECUTABLE={fake}")
    t.assert_refused("was rejected: not ocx JSON")


@case(needs="fake")
def contract_mismatch(t):
    doc = canary_doc(t)
    doc["contract"]["commands"]["exec"] = 3
    fake = fake_json(t, "fake", doc)
    t.configure(f"-DOCX_EXECUTABLE={fake}")
    t.assert_refused(f"OCX_EXECUTABLE={fake} was rejected: contract commands exec is 3, find_ocx needs 2")


@case(needs="fake")
def contract_missing_entry(t):
    doc = canary_doc(t)
    del doc["contract"]["commands"]["package env"]
    fake = fake_json(t, "fake", doc)
    t.configure(f"-DOCX_EXECUTABLE={fake}")
    t.assert_refused("contract commands package env is missing, find_ocx needs 2")


@case(needs="fake")
def contract_extras_tolerated(t):
    doc = canary_doc(t)
    doc["contract"]["future"] = 9
    fake = fake_json(t, "fake", doc)
    t.configure(f"-DOCX_EXECUTABLE={fake}")
    t.assert_result(fake, "explicit")


@case(needs="fake")
def reason_core_needs_three_parts(t):
    for version in ("1.2", "0.7"):
        doc = canary_doc(t)
        doc["version"] = version
        fake = fake_json(t, "fake", doc)
        t.configure(f"-DOCX_EXECUTABLE={fake}")
        t.assert_refused("was rejected: not ocx JSON")


@case(needs="fake")
def reason_no_contract(t):
    fake = t.fake("fake", stdout='{"version": "0.7.0"}\n')
    t.configure(f"-DOCX_EXECUTABLE={fake}")
    t.assert_refused("reports no contract")


@case()
def row1_semicolon_path(t):
    t.configure(f"-DOCX_EXECUTABLE={t.dir.as_posix()}/a;b/{EXE}")
    t.assert_refused("was rejected: contains a semicolon")


# --- row 2: OCX_INSTALL_BINARY + OCX_INSTALL_BINARY_SHA256 -----------------------


@case()
def row2_accepted_then_cached(t):
    source = t.copy_ocx(t.dir / "other" / EXE)
    digest = t.sha(source)
    t.configure(*pair(t, source, digest))
    t.assert_result(t.cached_bin(), "binary")
    record = Path(t.entry(), "source.json")
    t.expect(record.is_file(), "no source.json")
    t.expect(record.is_file() and digest in record.read_text(), "source.json lacks the hash")
    t.expect(not Path(t.root, ".staging", f"binary-{digest}").exists(), "staging directory left behind")
    # a later change of the source file changes nothing: the next configure finds the cache (row 5)
    append_junk(source)
    t.path = []
    t.configure()
    t.assert_result(t.cached_bin(), "cache")


@case()
def row2_environment(t):
    source = t.copy_ocx(t.dir / "other" / EXE)
    t.env.update(OCX_INSTALL_BINARY=source, OCX_INSTALL_BINARY_SHA256=t.sha(t.canary))
    t.configure()
    t.assert_result(t.cached_bin(), "binary")


@case()
def row2_outranks_pin(t):
    source = t.copy_ocx(t.dir / "other" / EXE)
    t.env["OCX_BINARY_PIN"] = t.previous
    t.configure(*pair(t, source, t.sha(t.canary)))
    t.assert_result(t.cached_bin(), "binary")


@case()
def row2_binary_without_hash(t):
    t.configure(f"-DOCX_INSTALL_BINARY={t.canary}")
    t.assert_refused("OCX_INSTALL_BINARY and OCX_INSTALL_BINARY_SHA256 must be set together")


@case()
def row2_hash_without_binary(t):
    t.configure(f"-DOCX_INSTALL_BINARY_SHA256={t.sha(t.canary)}")
    t.assert_refused("OCX_INSTALL_BINARY and OCX_INSTALL_BINARY_SHA256 must be set together")


@case()
def row2_relative(t):
    t.configure("-DOCX_INSTALL_BINARY=ocx", f"-DOCX_INSTALL_BINARY_SHA256={t.sha(t.canary)}")
    t.assert_refused("OCX_INSTALL_BINARY=ocx is not an absolute path")


@case()
def row2_bad_hex(t):
    t.configure(f"-DOCX_INSTALL_BINARY={t.canary}", f"-DOCX_INSTALL_BINARY_SHA256={t.sha(t.canary).upper()}")
    t.assert_refused("OCX_INSTALL_BINARY_SHA256 is not 64 lowercase hex digits")


@case()
def row2_wrong_hash(t):
    t.configure(*pair(t, t.canary, "0" * 64))
    t.assert_refused(f"sha256 of {t.canary} is {t.sha(t.canary)}")
    t.expect(not Path(t.root, t.canary_full).is_dir(), "mismatch was installed")


@case()
def row2_previous_refused(t):
    t.configure(*pair(t, t.previous))
    t.assert_refused(f"OCX_INSTALL_BINARY={t.previous} was rejected: {PREVIOUS_REASON}")
    t.expect(not Path(t.root, "0.6.8").is_dir(), "0.6.8 was installed")


@case()
def row2_missing_file(t):
    missing = t.p("nope")
    t.configure(f"-DOCX_INSTALL_BINARY={missing}", f"-DOCX_INSTALL_BINARY_SHA256={t.sha(t.canary)}")
    t.assert_refused(f"OCX_INSTALL_BINARY={missing} does not exist")


@case()
def row2_cmd(t):
    script = t.write("ocx.cmd", "@echo off\n")
    t.configure(f"-DOCX_INSTALL_BINARY={script}", f"-DOCX_INSTALL_BINARY_SHA256={t.sha(t.canary)}")
    t.assert_refused("is a .cmd script")


@case()
def row2_reinstall_idempotent(t):
    t.configure(*pair(t))
    t.assert_ok()
    t.configure(*pair(t))
    t.assert_result(t.cached_bin(), "binary")


@case()
def row2_replaces_damaged(t):
    t.configure(*pair(t))
    t.assert_ok()
    append_junk(t.cached_bin())
    t.configure(*pair(t))
    t.assert_result(t.cached_bin(), "binary")
    t.expect(t.sha(t.cached_bin()) == t.sha(t.canary), "the damaged entry was kept")


@case(skip={"windows": "chmod -x has no meaning on Windows"})
def row2_non_executable_source(t):
    source = t.copy_ocx(t.dir / "other" / EXE)
    os.chmod(source, 0o644)
    t.configure(*pair(t, source, t.sha(t.canary)))
    t.assert_result(t.cached_bin(), "binary")


@case()
def row2_parallel_configures(t):
    # parallel configures share one staging directory per hash
    digest = t.sha(t.canary)
    args = [f"-DOCX_INSTALL_BINARY={t.canary}", f"-DOCX_INSTALL_BINARY_SHA256={digest}"]
    for round_number in (1, 2, 3):
        shutil.rmtree(t.cache, ignore_errors=True)
        for rc, out in t.configure_many(4, *args):
            t.expect(rc == 0, f"round {round_number}: a configure failed: {out[-300:]}")


# --- row 3: OCX_BINARY_PIN ----------------------------------------------------------


@case()
def row3_accepted(t):
    t.env["OCX_BINARY_PIN"] = t.canary
    t.configure()
    t.assert_result(t.canary, "pin")


@case()
def row3_rejects_previous(t):
    t.env["OCX_BINARY_PIN"] = t.previous
    t.configure()
    t.assert_refused(f"OCX_BINARY_PIN={t.previous} was rejected: {PREVIOUS_REASON}")
    t.assert_out("inherited from an outer ocx")
    t.assert_out("-DOCX_EXECUTABLE=")
    t.assert_out("unset OCX_BINARY_PIN")


@case()
def row3_relative(t):
    t.env["OCX_BINARY_PIN"] = "ocx"
    t.configure()
    t.assert_refused("OCX_BINARY_PIN=ocx was rejected: is not an absolute path")
    t.assert_out("inherited from an outer ocx")


@case()
def row3_beaten_by_row1(t):
    t.env["OCX_BINARY_PIN"] = t.previous
    t.configure(f"-DOCX_EXECUTABLE={t.canary}")
    t.assert_result(t.canary, "explicit")


@case()
def row3_outranks_path(t):
    t.link_ocx("bin")
    t.env["OCX_BINARY_PIN"] = t.previous
    t.configure()
    t.assert_refused("inherited from an outer ocx")


@case()
def row3_rejects_cmd(t):
    script = t.write("ocx.cmd", "@echo off\n")
    t.env["OCX_BINARY_PIN"] = script
    t.configure()
    t.assert_refused("is a .cmd script")


# --- row 4: PATH ----------------------------------------------------------------------


@case()
def row4_skips_previous(t):
    first = t.link_ocx("first", t.previous)
    second = t.link_ocx("second")
    t.path = [t.p("first"), t.p("second")]
    t.configure()
    t.assert_result(second, "path")
    t.assert_out("skipped:")
    t.assert_out(f"{first}: {PREVIOUS_REASON}")


@case()
def row4_relative_entries_ignored(t):
    t.link_ocx("cwd/rel")
    t.path = ["rel", "", "."]
    t.configure("-DMODE=lazy")
    t.assert_refused("no usable ocx found, nothing on PATH or in the cache")


@case()
def row4_relative_entries_script_mode(t):
    # under -P a relative path resolves against the cwd
    t.link_ocx("cwd/rel")
    t.path = ["rel", "."]
    t.script()
    t.assert_fail()
    t.assert_no_out("source=path")


@case()
def row4_only_previous(t):
    link = t.link_ocx("bin", t.previous)
    t.configure("-DMODE=lazy")
    t.assert_refused("no usable ocx found, rejected:")
    t.assert_out(f"{link}: {PREVIOUS_REASON}")
    t.assert_out("add ocx_bootstrap() to the project, or pass -DOCX_BOOTSTRAP=ON, or set OCX_EXECUTABLE")


@case()
def row4_cmd_not_found_on_path(t):
    # find_program does not return ocx.cmd for NAMES ocx, so this reaches "found nothing", not the
    # .cmd guard (rows 1 and 3 reach that guard: row1_rejects_cmd, row3_rejects_cmd).
    t.write("bin/ocx.cmd", "@echo off\n")
    t.configure("-DMODE=lazy")
    t.assert_refused("no usable ocx found")


@case()
def row4_not_cached(t):
    link = t.link_ocx("bin")
    t.configure("-DMODE=lazy")
    t.assert_ok()
    cache_file = Path(t.dir, "build", "CMakeCache.txt").read_text(errors="replace")
    t.expect(link not in cache_file, "resolved path is in CMakeCache.txt")


@case()
def order_path_before_cache(t):
    t.configure(*pair(t))
    t.assert_ok()
    link = t.link_ocx("bin")
    t.configure()
    t.assert_result(link, "path")


@case()
def order_executable_before_binary(t):
    t.configure(f"-DOCX_EXECUTABLE={t.canary}", *pair(t))
    t.assert_result(t.canary, "explicit")
    t.expect(not Path(t.root, t.canary_full).exists(), "row 2 ran")


# --- row 5: the cache -------------------------------------------------------------------


@case()
def row5_tampered(t):
    t.configure(*pair(t))
    t.assert_ok()
    append_junk(t.cached_bin())
    t.path = []
    t.configure("-DMODE=lazy")
    t.assert_refused("no usable ocx found, rejected:")
    t.assert_out("sha256 differs from its source.json")


def plant_cache_entry(t, version, src, record=True):
    entry = Path(t.root, version, t.target)
    entry.mkdir(parents=True)
    shutil.copy2(src, entry / EXE)
    if record:
        (entry / "source.json").write_text(json.dumps({"binary_sha256": t.sha(src)}) + "\n")
    return posix(entry / EXE)


@case()
def row5_newest_first(t):
    t.configure(*pair(t))
    t.assert_ok()
    newer = plant_cache_entry(t, "0.9.0", t.previous)
    t.path = []
    t.configure()
    t.assert_result(t.cached_bin(), "cache")
    t.assert_out(f"{newer}: {PREVIOUS_REASON}")


@case()
def row5_no_source_json(t):
    plant_cache_entry(t, "0.7.0", t.canary, record=False)
    t.path = []
    t.configure("-DMODE=lazy")
    t.assert_refused("sha256 differs from its source.json")


@case()
def row5_release_before_prerelease(t):
    t.configure(*pair(t))
    t.assert_ok()
    release = plant_cache_entry(t, "0.7.0", t.canary)
    t.path = []
    t.configure()
    t.assert_result(release, "cache")


@case()
def row5_build_metadata_is_no_prerelease(t):
    t.configure(*pair(t))
    t.assert_ok()
    release = plant_cache_entry(t, "0.7.0+b", t.canary)
    t.path = []
    t.configure()
    t.assert_result(release, "cache")


# --- OCX_INSTALL_VERSION --------------------------------------------------------------------


@case()
def version_exact_ok(t):
    link = t.link_ocx("bin")
    t.configure("-DOCX_INSTALL_VERSION=0.7.0")
    t.assert_result(link, "path")


@case()
def version_exact_mismatch(t):
    t.configure(f"-DOCX_EXECUTABLE={t.canary}", "-DOCX_INSTALL_VERSION=0.7.1")
    t.assert_refused(f"was rejected: ocx {t.canary_full} is not the requested 0.7.1")


@case()
def version_path_mismatch(t):
    t.link_ocx("bin")
    t.env["OCX_INSTALL_VERSION"] = "0.8.0"
    t.configure("-DMODE=lazy")
    t.assert_refused("no usable ocx found")
    t.assert_out("is not the requested 0.8.0")


@case()
def version_latest_needs_download(t):
    t.link_ocx("bin")
    t.configure("-DMODE=lazy", "-DOCX_INSTALL_VERSION=latest")
    t.assert_refused("no usable ocx found")
    t.assert_out("OCX_INSTALL_VERSION=latest can only be met by a download")


@case()
def version_invalid(t):
    t.configure("-DMODE=lazy", "-DOCX_INSTALL_VERSION=../x")
    t.assert_refused("the requested version '../x' is not a version")


# --- OCX_BOOTSTRAP and ocx_bootstrap() ---------------------------------------------------------


@case()
def bootstrap_invalid_value(t):
    t.link_ocx("bin")
    t.configure("-DOCX_BOOTSTRAP=ALWAYS")
    t.assert_refused("OCX_BOOTSTRAP is 'ALWAYS', which is neither ON nor OFF")
    t.assert_out("ALWAYS was removed: call ocx_bootstrap(FORCE) or set OCX_INSTALL_FORCE=1")
    t.configure("-DOCX_BOOTSTRAP=always")
    t.assert_out("ALWAYS was removed")
    t.configure("-DOCX_BOOTSTRAP=maybe")
    t.assert_refused("OCX_BOOTSTRAP is 'maybe', which is neither ON nor OFF")
    t.assert_out("set OCX_BOOTSTRAP to ON or OFF, or unset it")
    t.assert_no_out("was removed")


@case()
def bootstrap_off_with_call(t):
    t.path = []
    t.configure("-DOCX_BOOTSTRAP=OFF")
    t.assert_refused("no usable ocx found")
    t.assert_out("OCX_BOOTSTRAP=OFF forbids the download")


@case()
def bootstrap_off_still_discovers(t):
    link = t.link_ocx("bin")
    t.configure("-DOCX_BOOTSTRAP=OFF")
    t.assert_result(link, "path")


@case()
def bootstrap_call_reaches_download(t):
    t.path = []
    t.configure()
    t.assert_refused(BELOW_FLOOR)


@case()
def bootstrap_on_reaches_download(t):
    t.path = []
    t.configure("-DMODE=lazy", "-DOCX_BOOTSTRAP=ON")
    t.assert_refused(BELOW_FLOOR)


@case()
def bootstrap_on_environment(t):
    t.path = []
    t.env["OCX_BOOTSTRAP"] = "on"
    t.configure("-DMODE=lazy")
    t.assert_fail()
    t.assert_out("OCX_BOOTSTRAP is 'on'")


@case()
def bootstrap_nothing_no_permission(t):
    t.path = []
    t.configure("-DMODE=lazy")
    t.assert_refused("no usable ocx found, nothing on PATH or in the cache")
    t.assert_out("add ocx_bootstrap() to the project, or pass -DOCX_BOOTSTRAP=ON, or set OCX_EXECUTABLE")


@case()
def bootstrap_lazy_resolves(t):
    link = t.link_ocx("bin")
    t.configure("-DMODE=lazy")
    t.assert_ok()
    t.assert_out(f"LAZY exe={link}")


@case()
def bootstrap_force_skips_discovery(t):
    t.link_ocx("bin")
    t.configure("-DBOOT_ARGS=FORCE")
    t.assert_refused(BELOW_FLOOR)


@case()
def bootstrap_force_skips_pin(t):
    t.env["OCX_BINARY_PIN"] = t.canary
    t.configure("-DBOOT_ARGS=FORCE")
    t.assert_refused(BELOW_FLOOR)


@case()
def bootstrap_install_force_values(t):
    # 1, true and yes in any case act like the FORCE argument: PATH and the inherited pin are skipped
    t.link_ocx("bin")
    for value in ("1", "true", "TRUE", "yes", "Yes"):
        t.configure(f"-DOCX_INSTALL_FORCE={value}")
        t.assert_refused(BELOW_FLOOR)
    t.env["OCX_INSTALL_FORCE"] = "1"
    t.configure()
    t.assert_refused(BELOW_FLOOR)
    del t.env["OCX_INSTALL_FORCE"]
    t.path = []
    t.env["OCX_BINARY_PIN"] = t.canary
    t.configure("-DOCX_INSTALL_FORCE=yes")
    t.assert_refused(BELOW_FLOOR)


@case()
def bootstrap_install_force_other_values(t):
    # any other value leaves discovery alone
    link = t.link_ocx("bin")
    for value in ("ON", "0", "no", "2"):
        t.configure(f"-DOCX_INSTALL_FORCE={value}")
        t.assert_result(link, "path")


@case()
def bootstrap_second_call_same_request(t):
    link = t.link_ocx("bin")
    t.configure("-DMODE=again")
    t.assert_ok()
    t.assert_out(f"AGAIN exe={link} full={t.canary_full} source=path")
    t.configure("-DMODE=again", f"-DBOOT_ARGS=VERSION;{t.canary_core}")
    t.assert_out(f"AGAIN exe={link} full={t.canary_full} source=path")
    t.configure("-DMODE=again", f"-DBOOT_ARGS=VERSION;{t.canary_full}")
    t.assert_out("source=path")


@case()
def bootstrap_second_call_other_version(t):
    t.link_ocx("bin")
    t.configure("-DMODE=again", "-DBOOT_ARGS=VERSION;0.7.1")
    t.assert_refused(f"ocx {t.canary_full} is already resolved, not the requested 0.7.1")
    t.assert_out(f"Fix: pass FORCE, or ask for {t.canary_core}")
    # FORCE resolves again, so the request is checked against the sources, not against the first call
    t.configure("-DMODE=again", "-DBOOT_ARGS=FORCE;VERSION;0.7.1")
    t.assert_refused("lists no ocx 0.7.1 for")


@case()
def bootstrap_version_ok(t):
    link = t.link_ocx("bin")
    t.configure("-DBOOT_ARGS=VERSION;0.7.0")
    t.assert_result(link, "path")


@case()
def bootstrap_version_mismatch(t):
    t.link_ocx("bin")
    t.configure("-DBOOT_ARGS=VERSION;0.7.1")
    t.assert_refused("lists no ocx 0.7.1 for")


@case()
def bootstrap_bad_argument(t):
    t.link_ocx("bin")
    t.configure("-DBOOT_ARGS=BOGUS")
    t.assert_refused("ocx_bootstrap: unexpected arguments: BOGUS")


@case()
def bootstrap_bad_triple(t):
    t.link_ocx("bin")
    t.configure("-DBOOT_ARGS=TRIPLE;../x")
    t.assert_refused("TRIPLE '../x' is not a target triple")


@case()
def bootstrap_triple_dots(t):
    # TRIPLE '..' would make the install delete the cache root
    for dots in ("..", ".", "..."):
        t.configure(f"-DBOOT_ARGS=TRIPLE;{dots}")
        t.assert_refused(f"TRIPLE '{dots}' is not a target triple")
    t.expect(not Path(t.root).exists(), "the cache was touched")


@case()
def bootstrap_empty_value(t):
    # an unset variable passed to the keyword
    t.link_ocx("bin")
    t.configure("-DMODE=emptyversion")
    t.assert_refused("ocx_bootstrap:")
    t.configure("-DMODE=emptytriple")
    t.assert_refused("ocx_bootstrap:")
    # a quoted "" is an empty value on every CMake: the module reads the arguments, not cmake_parse_arguments
    t.configure("-DMODE=emptyquoted")
    t.assert_refused("ocx_bootstrap: VERSION is empty")
    t.assert_out("Fix: set the variable that holds it before the call, or drop VERSION")


@case()
def bootstrap_semicolon_value(t):
    t.link_ocx("bin")
    t.configure("-DMODE=semiversion")
    t.assert_refused("ocx_bootstrap: VERSION contains a semicolon: 0.7.0;x")
    t.assert_no_out("report this as a find_ocx bug")
    t.configure("-DMODE=semitriple")
    t.assert_refused("ocx_bootstrap: TRIPLE contains a semicolon: a;b")


# --- environment, cache file, results ------------------------------------------------------------


@case()
def quiet_environment(t):
    link = t.link_ocx("bin")
    t.env["OCX_QUIET"] = "1"
    t.configure()
    t.assert_result(link, "path")
    t.assert_out("QUIET defined=yes value=1")


@case()
def quiet_unset(t):
    link = t.link_ocx("bin")
    t.configure()
    t.assert_result(link, "path")
    t.assert_out("QUIET defined=no")


@case()
def cache_file_clean(t):
    t.env.update(OCX_EXECUTABLE=t.canary, OCX_BOOTSTRAP="OFF")
    t.configure()
    t.assert_ok()
    cache_file = Path(t.dir, "build", "CMakeCache.txt").read_text(errors="replace")
    t.expect(t.canary not in cache_file, "binary path in CMakeCache.txt")
    t.expect(not re.search(r"OCX_EXECUTABLE|OCX_BOOTSTRAP|ocx_EXECUTABLE", cache_file), "OCX knob in CMakeCache.txt")


@case()
def target_and_subdirectory(t):
    link = t.link_ocx("bin")
    t.configure()
    t.assert_ok()
    t.assert_out(f"TARGET loc={link} global=TRUE type=EXECUTABLE")
    t.assert_out(f"SUB exe={link} source=path")


@case()
def results_in_scope(t):
    t.configure(f"-DOCX_EXECUTABLE={t.canary}")
    t.assert_out(f"version={t.canary_core} full={t.canary_full} source=explicit")


@case()
def script_mode(t):
    link = t.link_ocx("bin")
    t.script()
    t.assert_ok()
    t.assert_out(f"RESULT exe={link} version={t.canary_core} source=path")
    t.assert_out("TARGET no")


@case()
def script_mode_refusal(t):
    t.path = []
    t.script()
    t.assert_refused(BELOW_FLOOR)


@case(needs="fake")
def include_alone_runs_nothing(t):
    marker = t.p("marker")
    t.fake(f"bin/{EXE}", code=1, marker=marker)
    t.configure("-DMODE=none")
    t.assert_ok()
    t.assert_out("INCLUDED only")
    t.expect(not Path(marker).exists(), "include(ocx) ran a process")
    t.configure("-DMODE=lazy")
    t.assert_fail()
    t.expect(Path(marker).exists(), "sanity: the fake ocx never ran")


@case()
def second_copy_other_version(t):
    copy = t.dir / "copy" / "ocx.cmake"
    copy.parent.mkdir()
    text = Path(t.module).read_text(encoding="utf-8")
    copy.write_text(re.sub(r'(?m)^set\(__OCX_MODULE_VERSION "[^"]*"\)', 'set(__OCX_MODULE_VERSION "9.9.9")', text), encoding="utf-8", newline="\n")
    two = t.write("two.cmake", f'include("{t.module}")\ninclude("{posix(copy)}")\n')
    t.rc, t.out = t._run([str(t.cfg.cmake), "-P", two])
    t.assert_refused("two copies of ocx.cmake with different versions are loaded")


# --- cache root ------------------------------------------------------------------------------------


@case()
def cache_relative(t):
    t.env["OCX_BOOTSTRAP_CACHE"] = "relcache"
    t.configure(*pair(t))
    t.assert_refused("is not an absolute path without a semicolon")
    t.expect(not Path(t.dir, "cwd", "relcache").exists() and not Path(t.proj, "relcache").exists(), "a relative cache was created")


@case()
def cache_semicolon(t):
    t.env["OCX_BOOTSTRAP_CACHE"] = t.p("c;z")
    t.configure(*pair(t))
    t.assert_refused("is not an absolute path without a semicolon")
    t.expect(not Path(t.dir, "c").exists(), "a truncated cache was created")


@case()
def cache_relative_xdg_ignored(t):
    # The default cache root per host: a relative XDG_CACHE_HOME is invalid by the XDG spec, so ~/.cache.
    # macOS uses ~/Library/Caches and Windows %LOCALAPPDATA%, which this case also pins.
    t.env.update(OCX_BOOTSTRAP_CACHE="", XDG_CACHE_HOME="relx")
    t.configure(*pair(t))
    if WINDOWS:
        base = f"{t.home}/AppData/Local"
    elif MACOS:
        base = f"{t.home}/Library/Caches"
    else:
        base = f"{t.home}/.cache"
    t.assert_result(f"{base}/find_ocx/v1/{t.canary_full}/{t.target}/{EXE}", "binary")
    t.expect(not Path(t.dir, "cwd", "relx").exists(), "relx created")


@case(server=True)
def ca_bundle_every_row(t):
    ca = t.fx.ca
    t.configure(f"-DOCX_EXECUTABLE={t.canary}", f"-DOCX_INSTALL_CA_BUNDLE={ca}")
    t.assert_result(t.canary, "explicit")
    t.assert_out(f"EXTRA_CA {ca}")
    link = t.link_ocx("bin")
    t.configure(f"-DOCX_INSTALL_CA_BUNDLE={ca}")
    t.assert_result(link, "path")
    t.assert_out(f"EXTRA_CA {ca}")


@case()
def ca_bundle_invalid_without_download(t):
    missing = t.p("none.pem")
    t.configure(f"-DOCX_EXECUTABLE={t.canary}", f"-DOCX_INSTALL_CA_BUNDLE={missing}")
    t.assert_refused(f"OCX_INSTALL_CA_BUNDLE={missing} is not a file")


# --- the module text (static checks) -----------------------------------------------------------------


@case(once=True)
def static_chmod_guarded(t):
    # file(CHMOD) is a no-op to avoid on Windows, in every path
    lines = Path(t.module).read_text(encoding="utf-8").splitlines()
    for number, line in enumerate(lines):
        if "file(CHMOD" in line:
            t.expect(number > 0 and "CMAKE_HOST_WIN32" in lines[number - 1], f"file(CHMOD) without a CMAKE_HOST_WIN32 guard at line {number + 1}")


@case(once=True)
def static_row2_hashes_the_copy(t):
    # hashing the source would reopen a check-to-use gap
    t.expect('file(SHA256 "${staging}/${exe}" actual)' in Path(t.module).read_text(encoding="utf-8"), "row 2 no longer hashes the staged copy")
