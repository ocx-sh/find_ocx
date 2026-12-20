# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""ocx_module_update() and the `cmake -P ocx.cmake` entry.

A release is served by the fixture at /rel/<name>/v<version>/{SHA256SUMS,ocx.cmake,Findocx.cmake}. Its ocx.cmake
is the module under test with another version stamp, so an updated copy is a working module. The vendored pair
sits in <dir>/vend at version 0.4.0, a copy of it in <dir>/orig. Case names are the names of the scratch suite
these were ported from (tests/PORT.md); every refusal after a download started leaves the module directory
with the old pair and no staging directory.
"""

import re
import shutil
import subprocess
from pathlib import Path

from harness import HERE, NEW_SESSION, Skip, case, posix, sha256_file

STAGE = ".ocx-module-update-tmp"
NOT_ROOT = "file modes do not bind the superuser"
WIN_MODE = "a directory mode cannot be made read-only for its owner on Windows"
LINUX_ONLY = "the rename shim is an LD_PRELOAD library, so Linux only"
PAIR = ["Findocx.cmake", "ocx.cmake"]


def release(t, name, version, module=True):
    """A release directory below the fixture root, with a stamped module, a stub Findocx.cmake and its sums."""
    directory = t.fx.root / "rel" / name / f"v{version}"
    shutil.rmtree(directory, ignore_errors=True)
    directory.mkdir(parents=True)
    text = Path(t.cfg.module).read_text(encoding="utf-8")
    text = re.sub(r'(?m)^set\(__OCX_MODULE_VERSION "[^"]*"\)$', f'set(__OCX_MODULE_VERSION "{version}")', text)
    (directory / "ocx.cmake").write_text(text, encoding="utf-8", newline="\n")
    (directory / "Findocx.cmake").write_text(f"# Findocx stub {version}\n", encoding="utf-8", newline="\n")
    write_sums(directory)
    return directory


def write_sums(directory):
    lines = "".join(f"{sha256_file(directory / leaf)}  {leaf}\n" for leaf in ("ocx.cmake", "Findocx.cmake"))
    (directory / "SHA256SUMS").write_text(lines, encoding="ascii", newline="\n")


def new(t):
    """The vendored pair (module version 0.4.0) in <dir>/vend, kept in <dir>/orig. Again: a fresh pair."""
    t.vend = t.dir / "vend"
    orig = t.dir / "orig"
    for directory in (t.vend, orig):
        shutil.rmtree(directory, ignore_errors=True)
        directory.mkdir()
    shutil.copy2(t.cfg.module, t.vend / "ocx.cmake")
    (t.vend / "Findocx.cmake").write_text("# Findocx stub, vendored\n", encoding="utf-8", newline="\n")
    for leaf in PAIR:
        shutil.copy2(t.vend / leaf, orig / leaf)
    t.norm_slashes = True
    t.fx.clear_log()


def args(t, name, version):
    return [f"-DOCX_MODULE_UPDATE_VERSION=v{version}", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/rel/{name}"]


def run(t, *flags, env=None):
    """cmake -P ocx.cmake from the module directory."""
    cmd = [str(t.cfg.cmake), f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", *flags, "-P", "ocx.cmake"]
    t.rc, t.out = t._run(cmd, cwd=t.vend, extra_env=env)


def same(left, right):
    return Path(left).read_bytes() == Path(right).read_bytes()


def old_intact(t):
    t.expect(all(same(t.vend / leaf, t.dir / "orig" / leaf) for leaf in PAIR), "the old pair changed")


def pair_is(t, name, version):
    directory = t.fx.root / "rel" / name / f"v{version}"
    t.expect(all(same(t.vend / leaf, directory / leaf) for leaf in PAIR), f"the pair is not release {name} {version}")


def only_pair(t, stage_ok=False):
    left = sorted(p.name for p in t.vend.iterdir() if not (stage_ok and p.name == STAGE))
    t.expect(left == PAIR, f"the module directory holds: {left}")


def nothing_outside(t):
    stray = [p for name in ("home", "cwd", "other") for p in (t.dir / name).rglob("*")]
    t.expect(not stray and not Path(t.cache).exists(), f"a file was written outside the module directory: {stray[:1]}")


def api_via(t, name, release_name, text):
    directory = t.fx.root / "api"
    directory.mkdir(exist_ok=True)
    (directory / f"{name}.json").write_text(text, encoding="utf-8", newline="\n")
    return [f"-D__OCX_MODULE_UPDATE_API_URL={t.fx.url}/api/{name}.json", f"-D__OCX_MODULE_UPDATE_RELEASES_URL={t.fx.url}/rel/{release_name}"]


def staged(t):
    t.expect(not (t.vend / STAGE).exists(), "a refused update left the staging directory behind")


def refused(t, text):
    t.assert_refused(text)
    old_intact(t)
    staged(t)


# --- the happy path and its spellings ---------------------------------------------------------------


@case(server=True)
def su_happy(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, *args(t, "ok", "9.9.9"))
    t.assert_ok()
    t.assert_out("find_ocx: 0.4.0 -> 9.9.9 (v9.9.9)")
    pair_is(t, "ok", "9.9.9")
    only_pair(t)
    nothing_outside(t)
    t.assert_reqs("/rel/ok/v9.9.9/", 3)
    t.assert_reqs("^http ", 0)
    t.assert_reqs("SHA256SUMS", 1)


@case(server=True)
def su_absolute_path(t):
    new(t)
    release(t, "ok", "9.9.9")
    cmd = [str(t.cfg.cmake), f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", *args(t, "ok", "9.9.9"), "-P", str(t.vend / "ocx.cmake")]
    t.rc, t.out = t._run(cmd)
    t.assert_ok()
    pair_is(t, "ok", "9.9.9")
    only_pair(t)
    nothing_outside(t)


@case(server=True)
def su_version_without_v(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, "-DOCX_MODULE_UPDATE_VERSION=9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/rel/ok")
    t.assert_ok()
    t.assert_out("(v9.9.9)")
    pair_is(t, "ok", "9.9.9")


@case(server=True)
def su_environment_knobs(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, env={"OCX_MODULE_UPDATE_VERSION": "v9.9.9", "OCX_MODULE_UPDATE_URL": f"{t.fx.url}/rel/ok"})
    t.assert_ok()
    pair_is(t, "ok", "9.9.9")
    # a variable beats the environment
    new(t)
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", env={"OCX_MODULE_UPDATE_VERSION": "v1.1.1", "OCX_MODULE_UPDATE_URL": f"{t.fx.url}/rel/ok"})
    t.assert_ok()
    pair_is(t, "ok", "9.9.9")


@case(server=True)
def su_url_trailing_slash_and_fragment(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/rel/ok//#frag")
    t.assert_ok()
    pair_is(t, "ok", "9.9.9")
    t.assert_reqs("^https /rel/ok/v9.9.9/SHA256SUMS$", 1)


@case(server=True)
def su_latest_via_api(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, *api_via(t, "new", "ok", '{"tag_name": "v9.9.9", "name": "x"}'))
    t.assert_ok()
    t.assert_out("(v9.9.9)")
    pair_is(t, "ok", "9.9.9")
    t.assert_reqs("/api/new.json", 1)


@case(server=True)
def su_same_version_installs(t):
    new(t)
    release(t, "same", "0.4.0")
    run(t, *api_via(t, "same", "same", '{"tag_name": "v0.4.0"}'))
    t.assert_ok()
    t.assert_out("0.4.0 -> 0.4.0")


@case(server=True)
def su_api_bad(t):
    new(t)
    for i, body in enumerate(['{}', '{"tag_name": "../x"}', "not json", '{"tag_name": 5}', '{"tag_name": "v1;x"}'], start=1):
        run(t, *api_via(t, f"bad{i}", "ok", body))
        refused(t, "names no find_ocx release tag")


@case(server=True)
def su_api_404(t):
    new(t)
    run(t, f"-D__OCX_MODULE_UPDATE_API_URL={t.fx.url}/404/latest", f"-D__OCX_MODULE_UPDATE_RELEASES_URL={t.fx.url}/rel/ok")
    refused(t, "HTTP 404")
    t.assert_out("the latest release record")


# --- the entry points ---------------------------------------------------------------------------------


@case(server=True)
def su_command_form(t):
    new(t)
    release(t, "ok", "9.9.9")
    script = posix(HERE / "projects" / "selfupdate_script.cmake")
    base = [str(t.cfg.cmake), f"-DOCX_CMAKE={posix(t.vend / 'ocx.cmake')}", "-DCALL=1"]
    t.rc, t.out = t._run([*base, f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", *args(t, "ok", "9.9.9"), "-P", script])
    t.assert_ok()
    t.assert_out("0.4.0 -> 9.9.9 (v9.9.9)")
    t.assert_out("SCRIPT done")
    pair_is(t, "ok", "9.9.9")
    only_pair(t)
    t.rc, t.out = t._run([*base, "-DCALL_ARGS=x", "-P", script])
    t.assert_refused("ocx_module_update: unexpected arguments: x")


@case(server=True)
def su_configure_refused(t):
    release(t, "ok", "9.9.9")
    t.configure("-DMODE=selfupdate", "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/rel/ok")
    t.norm_slashes = True
    t.assert_refused("script mode only")
    t.assert_out("cmake [-DOCX_MODULE_UPDATE_VERSION=vX.Y.Z] -P <dir>/ocx.cmake")
    t.assert_no_reqs()


@case(server=True)
def su_include_makes_no_request(t):
    new(t)
    release(t, "ok", "9.9.9")
    script = posix(HERE / "projects" / "selfupdate_script.cmake")
    t.rc, t.out = t._run([str(t.cfg.cmake), f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", f"-DOCX_CMAKE={posix(t.vend / 'ocx.cmake')}", *args(t, "ok", "9.9.9"), "-P", script])
    t.assert_ok()
    t.assert_out("SCRIPT done")
    t.assert_no_reqs()
    old_intact(t)
    only_pair(t)
    t.configure("-DMODE=include", f"-DOCX_EXECUTABLE={t.canary}", *args(t, "ok", "9.9.9"), module=posix(t.vend / "ocx.cmake"))
    t.assert_ok()
    t.assert_out("INCLUDED only")
    t.assert_no_reqs()
    old_intact(t)
    only_pair(t)
    nothing_outside(t)


@case(server=True)
def su_updated_copy_handshake(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, *args(t, "ok", "9.9.9"))
    t.assert_ok()
    module = posix(t.vend / "ocx.cmake")
    t.configure("-DMODE=bootstrap", f"-DOCX_EXECUTABLE={t.canary}", module=module)
    t.assert_result(t.canary, "explicit")
    t.configure("-DMODE=bootstrap", f"-DOCX_EXECUTABLE={t.previous}", module=module)
    t.assert_refused("ocx 0.6.8 is below 0.7.0")


# --- trust and integrity ------------------------------------------------------------------------------


@case(server=True)
def su_tampered_module(t):
    new(t)
    directory = release(t, "tm", "9.9.9")
    with open(directory / "ocx.cmake", "ab") as handle:
        handle.write(b"x")
    run(t, *args(t, "tm", "9.9.9"))
    refused(t, "the release file ocx.cmake")
    t.assert_out("has sha256")
    t.assert_reqs("Findocx", 0)
    only_pair(t)
    nothing_outside(t)


# ocx.cmake was verified first and still did not replace the old one
@case(server=True)
def su_tampered_findocx(t):
    new(t)
    directory = release(t, "tf", "9.9.9")
    with open(directory / "Findocx.cmake", "ab") as handle:
        handle.write(b"x")
    run(t, *args(t, "tf", "9.9.9"))
    refused(t, "the release file Findocx.cmake")
    t.assert_out("has sha256")
    only_pair(t)
    nothing_outside(t)


SUMS_VARIANTS = ("missing", "extra", "upper", "short", "dotdot", "dup", "crlf", "huge", "empty", "semi", "bracket", "nul")


@case(server=True)
def su_sums_strict(t):
    new(t)
    for variant in SUMS_VARIANTS:
        directory = release(t, f"sums-{variant}", "9.9.9")
        h1, h2 = sha256_file(directory / "ocx.cmake"), sha256_file(directory / "Findocx.cmake")
        body = {
            "missing": f"{h1}  ocx.cmake\n",
            "extra": f"{h1}  ocx.cmake\n{h2}  Findocx.cmake\n{h1}  evil.sh\n",
            "upper": f"{h1.upper()}  ocx.cmake\n{h2}  Findocx.cmake\n",
            "short": f"{h1[:63]}  ocx.cmake\n{h2}  Findocx.cmake\n",
            "dotdot": f"{h1}  ocx.cmake\n{h2}  ../Findocx.cmake\n",
            "dup": f"{h1}  ocx.cmake\n{h1}  ocx.cmake\n{h2}  Findocx.cmake\n",
            "crlf": f"{h1}  ocx.cmake\r\n{h2}  Findocx.cmake\r\n",
            "huge": f"{h1}  ocx.cmake\n{h2}  Findocx.cmake\n" + " " * 4200,  # valid lines, then blanks past the 4096 byte cap
            "semi": f"{h1}  ocx.cmake;{h2}  Findocx.cmake\n",
            "bracket": f"{h1}  ocx.cmake\n{h2}  Findocx.cmake[x]\n",
            "nul": f"{h1}  ocx.cmake\n{h2}  Findocx.cmake\n\0",
            "empty": "",
        }[variant]
        (directory / "SHA256SUMS").write_bytes(body.encode("ascii"))
        t.fx.clear_log()
        run(t, *args(t, f"sums-{variant}", "9.9.9"))
        t.expect(t.rc != 0, f"variant {variant} was accepted")
        refused(t, "release SHA256SUMS")
        t.assert_reqs("cmake", 0)
        if variant in ("huge", "semi", "bracket", "nul"):
            t.assert_out("not a plain checksum list")


@case(server=True)
def su_sums_binary_mode_accepted(t):
    new(t)
    directory = release(t, "star", "9.9.9")
    # the sha256sum -b form, in any order
    (directory / "SHA256SUMS").write_text(
        f"{sha256_file(directory / 'Findocx.cmake')} *Findocx.cmake\n{sha256_file(directory / 'ocx.cmake')} *ocx.cmake\n", encoding="ascii", newline="\n"
    )
    run(t, *args(t, "star", "9.9.9"))
    t.assert_ok()
    pair_is(t, "star", "9.9.9")


@case(server=True)
def su_no_module_version(t):
    new(t)
    directory = release(t, "nv", "9.9.9")
    (directory / "ocx.cmake").write_text('message(STATUS "not a module")\n', encoding="utf-8", newline="\n")
    write_sums(directory)
    run(t, *args(t, "nv", "9.9.9"))
    refused(t, "states no module version")
    only_pair(t)


@case(server=True)
def su_bad_module_version(t):
    new(t)
    directory = release(t, "bv", "9.9.9")
    text = (directory / "ocx.cmake").read_text(encoding="utf-8").replace('set(__OCX_MODULE_VERSION "9.9.9")', 'set(__OCX_MODULE_VERSION "banana")')
    (directory / "ocx.cmake").write_text(text, encoding="utf-8", newline="\n")
    write_sums(directory)
    run(t, *args(t, "bv", "9.9.9"))
    refused(t, "which is not X.Y.Z")


# --- URL rules ------------------------------------------------------------------------------------------


@case(server=True)
def su_http_url(t):
    new(t)
    url = f"http://127.0.0.1:{t.fx.http_port}/rel/ok"
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={url}")
    refused(t, f"OCX_MODULE_UPDATE_URL {url} is not an https URL")
    t.assert_no_reqs()


@case(server=True)
def su_url_with_at(t):
    new(t)
    port = t.fx.https_port
    for url in (f"https://bob:s3cr3tpw@127.0.0.1:{port}/rel/ok", f"https://bob:s3cr3t/pw@127.0.0.1:{port}/rel/ok"):
        run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={url}")
        t.assert_refused("carries credentials in the URL")
        t.assert_no_out("s3cr3t")
        t.assert_no_out("bob")
        t.assert_no_reqs()
    run(t, f"-D__OCX_MODULE_UPDATE_API_URL=https://bob:s3cr3tpw@127.0.0.1:{port}/api/new.json", f"-D__OCX_MODULE_UPDATE_RELEASES_URL={t.fx.url}/rel/ok")
    t.assert_refused("carries credentials in the URL")
    t.assert_no_out("s3cr3tpw")
    t.assert_no_reqs()
    old_intact(t)


@case(server=True)
def su_url_bad_characters(t):
    new(t)
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/rel/ok;x")
    t.assert_refused("holds a character that a URL should not carry")
    t.assert_no_reqs()


@case(server=True)
def su_url_no_host(t):
    new(t)
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", "-DOCX_MODULE_UPDATE_URL=https:///x")
    t.assert_refused("has no host")
    t.assert_no_reqs()


@case(server=True)
def su_mirror_needs_version(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/rel/ok")
    refused(t, "OCX_MODULE_UPDATE_URL is set without OCX_MODULE_UPDATE_VERSION")
    t.assert_out("-DOCX_MODULE_UPDATE_VERSION=vX.Y.Z")
    t.assert_no_reqs()


@case(server=True)
def su_bad_tags(t):
    new(t)
    for tag in ("v1/../x", "latest", "v", "..", "v1;2", "v1 2"):
        run(t, f"-DOCX_MODULE_UPDATE_VERSION={tag}", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/rel/ok")
        t.assert_refused("is not a find_ocx release tag")
        t.assert_no_reqs()
    old_intact(t)


# --- transport ----------------------------------------------------------------------------------------------


@case(server=True)
def su_redirect_to_http(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/redir/rel/ok")
    refused(t, "redirected to plain http")
    t.assert_reqs("^http /rel/ok/v9.9.9/SHA256SUMS", 1)
    t.assert_reqs("cmake", 0)
    only_pair(t)


@case(server=True)
def su_redirect_to_ftp(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/redirf/rel/ok")
    refused(t, "redirected to ftp")
    t.assert_reqs("cmake", 0)
    only_pair(t)


@case(server=True)
def su_ca_bundle_semicolon(t):
    # a ';' in the bundle would add file(DOWNLOAD) options: TLS_VERIFY OFF accepts the untrusted fixture certificate
    new(t)
    release(t, "ok", "9.9.9")
    bogus = t.dir / "bogus.pem"
    bogus.write_text("not a certificate\n", encoding="ascii")
    run(t, f"-DOCX_INSTALL_CA_BUNDLE={posix(bogus)};TLS_VERIFY;OFF", "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/rel/ok")
    refused(t, "is not a file")
    t.assert_no_reqs()
    only_pair(t)


@case(server=True)
def su_redirect_to_https_followed(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/redirs/rel/ok")
    t.assert_ok()
    pair_is(t, "ok", "9.9.9")
    t.assert_reqs("^https /redirs/rel/ok/v9.9.9/", 3)
    t.assert_reqs("^http ", 0)


@case(server=True)
def su_404_final(t):
    new(t)
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/404?token=s3cr3tpw")
    refused(t, "HTTP 404")
    t.assert_out("1 attempt")
    t.assert_reqs("/404/", 1)
    t.assert_no_out("s3cr3tpw")


@case(server=True)
def su_500_retried(t):
    new(t)
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/500")
    refused(t, "HTTP 500")
    t.assert_out("3 attempt")
    t.assert_reqs("/500/", 3)


# a 503, then the file, for each of three
@case(server=True)
def su_flaky_then_ok(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/flaky/rel/ok?run=su")
    t.assert_ok()
    t.assert_no_out("CMake Error")
    pair_is(t, "ok", "9.9.9")
    t.assert_reqs("flaky/rel/ok/v9.9.9/", 6)


@case(server=True)
def su_refused_connection(t):
    new(t)
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", "-DOCX_MODULE_UPDATE_URL=https://127.0.0.1:1/rel")
    refused(t, "curl error 7")
    t.assert_out("3 attempt")


# --- the directory, the staging and the direction -----------------------------------------------------------


@case(server=True, skip={"windows": WIN_MODE})
def su_unwritable_directory(t):
    import os

    new(t)
    if hasattr(os, "geteuid") and os.geteuid() == 0:
        raise Skip(NOT_ROOT)
    release(t, "ok", "9.9.9")
    t.vend.chmod(0o555)
    try:
        run(t, *args(t, "ok", "9.9.9"))
    finally:
        t.vend.chmod(0o755)
    t.assert_refused(f"cannot write in {posix(t.vend)}")
    t.assert_no_reqs()
    old_intact(t)
    only_pair(t)


@case(server=True)
def su_stale_staging_wiped(t):
    new(t)
    release(t, "ok", "9.9.9")
    stage = t.vend / STAGE
    (stage / "sub").mkdir(parents=True)
    for leaf in ("ocx.cmake", "SHA256SUMS", "sub/junk"):
        (stage / leaf).write_text("stale\n", encoding="utf-8")
    run(t, *args(t, "ok", "9.9.9"))
    t.assert_ok()
    pair_is(t, "ok", "9.9.9")
    only_pair(t)
    # a failed run leaves nothing, and the next run starts clean
    new(t)
    directory = release(t, "tf", "9.9.9")
    with open(directory / "Findocx.cmake", "ab") as handle:
        handle.write(b"x")
    run(t, *args(t, "tf", "9.9.9"))
    refused(t, "has sha256")
    run(t, *args(t, "ok", "9.9.9"))
    t.assert_ok()
    pair_is(t, "ok", "9.9.9")
    only_pair(t)


@case(server=True)
def su_older_refused_without_version(t):
    new(t)
    release(t, "old", "0.3.0")
    run(t, *api_via(t, "old", "old", '{"tag_name": "v0.3.0"}'))
    refused(t, "release v0.3.0 holds module 0.3.0, lower than the running 0.4.0")
    t.assert_out("-DOCX_MODULE_UPDATE_VERSION=v0.3.0")
    only_pair(t)


@case(server=True)
def su_older_installed_by_explicit_version(t):
    new(t)
    release(t, "old", "0.3.0")
    run(t, *args(t, "old", "0.3.0"))
    t.assert_ok()
    t.assert_out("find_ocx: 0.4.0 -> 0.3.0 (v0.3.0)")
    pair_is(t, "old", "0.3.0")


@case(server=True)
def su_prerelease_below_its_release(t):
    new(t)
    release(t, "rc", "0.4.0-rc.1")
    run(t, *api_via(t, "rc", "rc", '{"tag_name": "v0.4.0-rc.1"}'))
    refused(t, "lower than the running 0.4.0")
    run(t, *args(t, "rc", "0.4.0-rc.1"))
    t.assert_ok()
    pair_is(t, "rc", "0.4.0-rc.1")


@case(server=True)
def su_without_findocx(t):
    new(t)
    (t.vend / "Findocx.cmake").unlink()
    release(t, "ok", "9.9.9")
    run(t, *args(t, "ok", "9.9.9"))
    t.assert_ok()
    t.assert_out("no Findocx.cmake next to this file, skipped")
    t.expect(same(t.vend / "ocx.cmake", t.fx.root / "rel" / "ok" / "v9.9.9" / "ocx.cmake"), "ocx.cmake not replaced")
    left = sorted(p.name for p in t.vend.iterdir())
    t.expect(left == ["ocx.cmake"], f"the module directory holds: {left}")


@case(server=True)
def su_unsavable_pair_stays(t):
    new(t)
    (t.vend / "Findocx.cmake").unlink()
    (t.vend / "Findocx.cmake").mkdir()
    release(t, "ok", "9.9.9")
    run(t, *args(t, "ok", "9.9.9"))
    t.assert_refused("cannot save")
    t.expect(same(t.vend / "ocx.cmake", t.dir / "orig" / "ocx.cmake"), "ocx.cmake was replaced next to a Findocx.cmake that was not")


@case(server=True)
def su_tag_must_equal_module_version(t):
    new(t)
    directory = release(t, "st", "1.0.0")
    text = (directory / "ocx.cmake").read_text(encoding="utf-8").replace('set(__OCX_MODULE_VERSION "1.0.0")', 'set(__OCX_MODULE_VERSION "7.7.7")')
    (directory / "ocx.cmake").write_text(text, encoding="utf-8", newline="\n")
    write_sums(directory)
    run(t, *args(t, "st", "1.0.0"))
    refused(t, "release v1.0.0 holds module 7.7.7, whose version is not the tag")
    only_pair(t)


@case(server=True)
def su_query_reaches_every_request(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, "-DOCX_MODULE_UPDATE_VERSION=v9.9.9", f"-DOCX_MODULE_UPDATE_URL={t.fx.url}/rel/ok?token=abc")
    t.assert_ok()
    pair_is(t, "ok", "9.9.9")
    for leaf in ("SHA256SUMS", "ocx.cmake", "Findocx.cmake"):
        t.assert_reqs(rf"^https /rel/ok/v9.9.9/{leaf}\?token=abc$", 1)


@case(server=True)
def su_api_record_size_cap(t):
    new(t)
    release(t, "ok", "9.9.9")
    run(t, *api_via(t, "big", "ok", '{"tag_name": "v9.9.9", "pad": "' + "a" * 1100000 + '"}'))
    refused(t, "the latest release record is larger than 1 MiB")
    only_pair(t)


@case(server=True)
def su_module_path_with_semicolon(t):
    new(t)
    release(t, "ok", "9.9.9")
    moved = t.dir / "vend;x"
    t.vend.rename(moved)
    t.vend = moved
    run(t, *args(t, "ok", "9.9.9"))
    t.assert_refused("holds a semicolon")
    t.assert_no_reqs()
    t.expect(all(same(t.vend / leaf, t.dir / "orig" / leaf) for leaf in PAIR), "the old pair changed")


def build_shim(t):
    """An LD_PRELOAD library that makes rename() fail; a Skip when no C compiler is at hand."""
    cc = shutil.which("cc") or shutil.which("gcc") or shutil.which("clang")
    if not cc:
        raise Skip("no C compiler to build the rename shim")
    shim = t.dir / "rename_shim.so"
    done = subprocess.run([cc, "-shared", "-fPIC", "-o", str(shim), str(HERE / "projects" / "rename_shim.c"), "-ldl"], capture_output=True, **NEW_SESSION)
    if done.returncode != 0:
        raise Skip("the rename shim does not build here: " + done.stderr.decode("utf-8", "replace")[-200:])
    return str(shim)


# A rename that fails needs a shim: no file mode makes rename() fail for the owner on Linux.
@case(server=True, skip={"windows": LINUX_ONLY, "macos": LINUX_ONLY})
def su_rollback_restores_first_file(t):
    new(t)
    shim = build_shim(t)
    release(t, "ok", "9.9.9")
    run(t, *args(t, "ok", "9.9.9"), env={"LD_PRELOAD": shim, "FAIL_NEW": "/Findocx.cmake"})
    refused(t, "the old files are back in place")
    only_pair(t)


@case(server=True, skip={"windows": LINUX_ONLY, "macos": LINUX_ONLY})
def su_rollback_fails_keeps_old_copies(t):
    new(t)
    shim = build_shim(t)
    release(t, "ok", "9.9.9")
    stage = t.vend / STAGE
    (stage / "sub").mkdir(parents=True)  # the run must wipe these
    (stage / "sub" / "junk").write_text("junk\n", encoding="utf-8")
    (stage / "stale-extra").write_text("junk\n", encoding="utf-8")
    run(t, *args(t, "ok", "9.9.9"), env={"LD_PRELOAD": shim, "FAIL_NEW": "/Findocx.cmake", "FAIL_OLD": "old-ocx"})
    t.assert_refused("could not restore all old files, which are saved in")
    t.expect(
        same(stage / "old-ocx.cmake", t.dir / "orig" / "ocx.cmake") and same(stage / "old-Findocx.cmake", t.dir / "orig" / "Findocx.cmake"),
        "the old copies are not kept in staging",
    )
    t.expect(not (stage / "sub").exists() and not (stage / "stale-extra").exists(), "stale staging files survived the wipe")


# --- the 0.4 names of the module update --------------------------------------------------------------


@case(server=True)
def su_old_variables_refused(t):
    # cmake -P is script mode: the removed-variable refusal reaches it before any request
    new(t)
    release(t, "ok", "9.9.9")
    for old, new_name in (("OCX_SELF_UPDATE_VERSION", "OCX_MODULE_UPDATE_VERSION"), ("OCX_SELF_UPDATE_URL", "OCX_MODULE_UPDATE_URL")):
        run(t, f"-D{old}=v9.9.9", *args(t, "ok", "9.9.9"))
        refused(t, f"the CMake variable {old} is no longer read")
        t.assert_out(f"use {new_name}")
    t.assert_no_reqs()


@case(server=True)
def su_old_command_refused(t):
    new(t)
    script = posix(HERE / "projects" / "selfupdate_script.cmake")
    t.rc, t.out = t._run([str(t.cfg.cmake), f"-DOCX_CMAKE={posix(t.vend / 'ocx.cmake')}", "-DOLD_COMMAND=1", "-P", script])
    t.assert_refused("ocx_self_update was removed in find_ocx 0.5")
    t.assert_out("use ocx_module_update()")
