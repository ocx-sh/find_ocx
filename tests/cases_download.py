# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""The download path (discovery row 6) against the per-test HTTPS fixture of harness.py.

Case names are the names of the scratch suite these were ported from (tests/PORT.md).
"""

import re
import shutil
import stat
import time
from pathlib import Path

from harness import EXE, WINDOWS, case, other_target

BELOW_FLOOR = "ocx 0.6.6 is below 0.7.0, the oldest ocx this module drives"
CARRIES = "carries credentials"


def mirror(t, base):
    t.env["OCX_INSTALL_MIRROR_URL"] = base


def good_url(t, tag="v0.7.0"):
    return f"{t.fx.url}/good/{tag}/{t.fx.fname}"


@case(server=True)
def dl_happy(t):
    t.configure(*t.dl("m-good"))
    t.assert_result(t.cached_bin(), "download")
    t.assert_out(f"version={t.canary_core} full={t.canary_full}")
    t.assert_out("checked by TLS alone")
    t.assert_out(f"EXTRA_CA {t.fx.ca}")
    record = Path(t.entry(), "source.json")
    t.expect(record.is_file(), "no source.json")
    text = t.source_json() if record.is_file() else ""
    for needle, label in (
        ('"source": "download"', "source"),
        (f'"archive": "{good_url(t)}"', "archive url"),
        (f'"archive_sha256": "{t.fx.good_sha()}"', "archive sha"),
        (f'"binary_sha256": "{t.sha(t.canary)}"', "binary sha"),
        (f'"manifest": "{t.fx.url}/m-good.json"', "manifest"),
        ('"requested": "0.7.0"', "requested"),
        (f'"target": "{t.target}"', "target"),
    ):
        t.expect(needle in text, f"source.json: {label}")
    t.staging_empty()
    # second configure: no PATH, no network knob; the cache answers and the server hears nothing
    t.fx.clear_log()
    t.path = []
    t.configure()
    t.assert_result(t.cached_bin(), "cache")
    t.assert_no_reqs()


@case(server=True)
def dl_hashed_manifest(t):
    t.configure(f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", f"-DOCX_INSTALL_DIST_URL={t.fx.hashed_manifest()}")
    t.assert_result(t.cached_bin(), "download")
    t.assert_no_out("TLS alone")


@case(server=True)
def dl_hashed_manifest_changed(t):
    t.configure(f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", f"-DOCX_INSTALL_DIST_URL={t.fx.hashed_manifest(changed=True)}")
    t.assert_refused("has sha256")
    t.no_entry()
    t.assert_reqs("hashed-bad", 1)


@case(server=True)
def dl_mirror_rewrite(t):
    # the row url is the tampered copy: only the mirror yields a good archive
    t.configure(*t.dl("m-tampered"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/good/")
    t.assert_result(t.cached_bin(), "download")
    t.assert_reqs(re.escape(f"/good/v0.7.0/{t.fx.fname}"), 1)
    t.assert_reqs("/tampered/", 0)
    t.expect(f'"archive": "{t.fx.url}/good/v0.7.0/' in t.source_json(), "source.json: mirrored url")


@case(server=True)
def dl_http_manifest(t):
    t.configure(f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", f"-DOCX_INSTALL_DIST_URL=http://127.0.0.1:{t.fx.http_port}/m-good.json")
    t.assert_refused("is not an https URL")
    t.assert_no_reqs()
    t.no_entry()


@case(server=True)
def dl_http_mirror(t):
    plain = f"http://127.0.0.1:{t.fx.http_port}/good"
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={plain}")
    t.assert_refused(f"OCX_INSTALL_MIRROR_URL {plain} is not an https URL")
    t.assert_no_reqs()


@case()
def dl_file_url_names_binary_pair(t):
    # 0.4 took file:// for a local manifest or mirror; the refusal names the form that replaces it
    for knob in ("OCX_INSTALL_DIST_URL", "OCX_INSTALL_MIRROR_URL"):
        url = "file:///somewhere/else"
        t.configure("-DOCX_BOOTSTRAP=ON", f"-D{knob}={url}")
        t.assert_refused(f"{knob} {url} is not an https URL")
        t.assert_out("a file:// URL was removed")
        t.assert_out("OCX_INSTALL_BINARY to its absolute path and OCX_INSTALL_BINARY_SHA256 to its sha256")
    # a plain http URL keeps its text
    t.configure("-DOCX_BOOTSTRAP=ON", "-DOCX_INSTALL_DIST_URL=http://127.0.0.1:9/m.json")
    t.assert_refused("use an https:// URL; plain http is never used")


@case(server=True)
def dl_http_row_url(t):
    t.configure(*t.dl("m-httprow"))
    t.assert_refused("is not an https URL")
    t.assert_reqs("/good/", 0)
    t.no_entry()


@case(server=True)
def dl_userinfo_manifest(t):
    t.env["OCX_INSTALL_DIST_URL"] = f"https://bob:s3cr3tpw@{t.fx.host}:{t.fx.https_port}/m-good.json"
    t.configure(f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}")
    t.assert_refused(CARRIES)
    t.assert_no_out("s3cr3tpw")
    t.assert_no_out("bob")
    t.assert_no_reqs()


@case(server=True)
def dl_userinfo_mirror(t):
    mirror(t, f"https://bob:s3cr3tpw@{t.fx.host}:{t.fx.https_port}/good")
    t.configure(*t.dl("m-good"))
    t.assert_refused(CARRIES)
    t.assert_no_out("s3cr3tpw")
    t.assert_no_out("bob")
    t.assert_reqs("/good/", 0)


@case(server=True)
def dl_userinfo_odd_password(t):
    # '/', '?' and '#' in a password move the '@' out of the authority
    for user in ("bob:hunter/2secret", "bob:hunter?2secret", "bob:hunter#2secret"):
        t.env = {"OCX_INSTALL_DIST_URL": f"https://{user}@{t.fx.host}:{t.fx.https_port}/m-good.json"}
        t.configure(f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}")
        t.assert_refused(CARRIES)
        for secret in ("2secret", "hunter", "bob"):
            t.assert_no_out(secret)
        t.env = {"OCX_INSTALL_MIRROR_URL": f"https://{user}@{t.fx.host}:{t.fx.https_port}/good"}
        t.configure(*t.dl("m-good"))
        t.assert_refused(CARRIES)
        for secret in ("2secret", "hunter", "bob"):
            t.assert_no_out(secret)
    t.assert_reqs("/good/", 0)


@case(server=True)
def dl_userinfo_row_url(t):
    for name in ("m-userrow", "m-userrow2"):
        t.configure(*t.dl(name))
        t.assert_refused(CARRIES)
        for secret in ("s3cr3tpw", "2secret", "bob"):
            t.assert_no_out(secret)
    t.assert_reqs("/good/", 0)
    t.no_entry()


@case(server=True)
def dl_token_in_mirror_query(t):
    mirror(t, f"{t.fx.url}/good?token=TKN-4f9a-secret")
    t.configure(*t.dl("m-good"))
    t.assert_result(t.cached_bin(), "download")
    t.assert_no_out("TKN-4f9a")
    t.expect(t.fx.requests("TKN-4f9a") > 0, "sanity: the token never reached the server")
    t.expect(not t.tree_contains(t.cache, "TKN-4f9a"), "token in the cache")
    t.expect(not t.tree_contains(t.dir / "build", "TKN-4f9a"), "token under the build directory")
    # and on a failure too, against a cold cache
    shutil.rmtree(t.cache, ignore_errors=True)
    mirror(t, f"{t.fx.url}/404?token=TKN-4f9a-secret")
    t.configure(*t.dl("m-good"))
    t.assert_refused("HTTP 404")
    t.assert_no_out("TKN-4f9a")


@case(server=True)
def dl_no_ca_bundle(t):
    started = time.monotonic()
    t.configure(f"-DOCX_INSTALL_DIST_URL={t.fx.mf('m-good')}")
    t.assert_refused("curl error 60")
    t.assert_out("OCX_INSTALL_CA_BUNDLE")
    t.expect(time.monotonic() - started < 3, "TLS failure was retried")
    t.no_entry()


@case(server=True)
def dl_ca_bundle_missing_file(t):
    missing = t.p("none.pem")
    t.configure(f"-DOCX_INSTALL_CA_BUNDLE={missing}", f"-DOCX_INSTALL_DIST_URL={t.fx.mf('m-good')}")
    t.assert_refused(f"OCX_INSTALL_CA_BUNDLE={missing} is not a file")
    t.assert_no_reqs()


@case(server=True)
def dl_extra_ca_certs_wins(t):
    t.env["OCX_EXTRA_CA_CERTS"] = t.fx.ca
    t.configure(*t.dl("m-good"))
    t.assert_ok()
    t.assert_out("EXTRA_CA ")
    t.assert_no_out(f"EXTRA_CA {t.fx.ca}")


@case(server=True)
def dl_404_final(t):
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/404")
    t.assert_refused("HTTP 404")
    t.assert_reqs("/404/", 1)
    t.no_entry()
    t.no_staged_files()


@case(server=True)
def dl_500_retried(t):
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/500")
    t.assert_refused("HTTP 500")
    t.assert_out("3 attempt")
    t.assert_reqs("/500/", 3)
    t.no_entry()
    t.no_staged_files()


@case(server=True)
def dl_flaky_then_ok(t):
    # one 503, then the archive: the configure must stay clean
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/flaky/good?run={t.cfg.label}")
    t.assert_result(t.cached_bin(), "download")
    t.assert_no_out("CMake Error")
    t.assert_reqs("flaky/good/v0.7.0/", 2)


@case(server=True)
def dl_429_retried(t):
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/429")
    t.assert_refused("HTTP 429")
    t.assert_reqs("/429/", 3)


@case(server=True)
def dl_408_retried(t):
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/408")
    t.assert_refused("HTTP 408")
    t.assert_reqs("/408/", 3)


@case(server=True)
def dl_timeout_retried(t):
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/slow", "-D__OCX_DOWNLOAD_TIMEOUT=1")
    t.assert_refused("curl error 28")
    t.assert_reqs("/slow/", 3)
    t.no_entry()
    t.no_staged_files()


@case(server=True)
def dl_refused_connection_retried(t):
    t.configure(*t.dl("m-good"), "-DOCX_INSTALL_MIRROR_URL=https://127.0.0.1:1/good")
    t.assert_refused("curl error 7")
    t.assert_out("3 attempt")


@case(server=True)
def dl_redirect_to_http(t):
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/redir/good")
    t.assert_refused("redirected to plain http")
    t.assert_reqs("^http /good/v0.7.0/", 1)  # it followed, then refused
    t.no_entry()
    t.no_staged_files()


@case(server=True)
def dl_redirect_to_ftp(t):
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/redirf/good")
    t.assert_refused("redirected to ftp")
    t.assert_no_out("curl error")
    t.assert_reqs("/redirf/good/v0.7.0/", 1)  # refused at the first hop, not retried
    t.no_entry()
    t.no_staged_files()


@case(server=True)
def dl_redirect_to_http_then_404(t):
    # the http hop fails: the user still sees the real cause
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/redir/missing")
    t.assert_refused("redirected to plain http")
    t.assert_reqs("^http /missing/", 1)
    t.no_entry()


@case(server=True)
def dl_tampered_archive(t):
    t.configure(*t.dl("m-tampered"))
    t.assert_refused("has sha256")
    t.assert_out("a changed byte is refused")
    t.assert_no_out("HASH mismatch")
    t.no_entry()
    t.no_staged_files()
    t.configure(*t.dl("m-good"))
    t.assert_result(t.cached_bin(), "download")


@case(server=True)
def dl_dotdot_member(t):
    t.configure(*t.dl("m-dotdot"))
    t.assert_refused("holds a member with a '..' segment")
    t.no_entry()
    staging = Path(t.root, ".staging", f"0.7.0-{t.target}")
    t.expect(not (staging / "evil").exists(), "evil written next to the extraction dir")
    t.expect(not (staging / "x").exists(), "extraction started")


@case(server=True)
def dl_absolute_member(t):
    t.configure(*t.dl("m-abs"))
    t.assert_refused("holds an absolute member")
    t.no_entry()
    t.expect(not (t.fx.absdir / "evil-abs").exists(), "absolute member was written")


@case(server=True)
def dl_symlink_binary(t):
    t.configure(*t.dl("m-symlink"))
    t.assert_refused("holds a member that is not a plain file or directory")
    t.no_entry()


@case(server=True)
def dl_hardlink_member(t):
    # CMake 3.25 would extract the link to the outside file and chmod it
    outside = t.fx.absdir / "hl-target"
    outside.write_text("outside\n")
    if not WINDOWS:
        outside.chmod(0o600)
    t.configure(*t.dl("m-hardlink"))
    t.assert_refused("holds a member that is not a plain file or directory")
    t.no_entry()
    if not WINDOWS:
        t.expect(stat.S_IMODE(outside.stat().st_mode) == 0o600, "the outside file was chmodded")


@case(server=True)
def dl_link_through_symlink(t):
    # no member name is absolute or has '..'
    t.configure(*t.dl("m-xp"))
    t.assert_refused("holds a member that is not a plain file or directory")
    t.no_entry()
    t.expect(not (t.fx.absdir / "evil-link").exists(), "a member was written through a symlink")


@case(server=True)
def dl_missing_member(t):
    t.configure(*t.dl("m-nomember"))
    t.assert_refused(f"holds neither ocx-{t.target}/{EXE} nor {EXE}")
    t.no_entry()


@case(server=True)
def dl_member_names(t):
    t.configure(*t.dl("m-dotbs"))
    t.assert_refused("holds a member with a '..' segment")
    t.configure(*t.dl("m-semi"))
    t.assert_refused("has a member name with a semicolon")
    t.no_entry()


@case(server=True)
def dl_not_an_archive(t):
    t.configure(*t.dl("m-nottar"))
    t.assert_refused("could not list the archive")
    t.no_entry()


@case(server=True)
def dl_zip_flat(t):
    t.configure(*t.dl("m-zipflat"))
    t.assert_result(t.cached_bin(), "download")
    t.expect(Path(t.cached_bin()).is_file(), "no binary")
    if not WINDOWS:
        t.expect(bool(Path(t.cached_bin()).stat().st_mode & stat.S_IXUSR), "binary not executable")


@case(server=True)
def dl_wrong_version_binary(t):
    t.configure(*t.dl("m-wrongver"))
    t.assert_refused("the ocx downloaded from")
    t.assert_out("ocx 0.6.8 is below 0.7.0")
    t.no_entry()
    t.expect(not Path(t.root, "0.6.8").is_dir(), "0.6.8 installed")


@case(server=True)
def dl_version_mismatch(t):
    # the row says 0.7.1, the archive holds 0.7.0
    t.configure(*t.dl("m-ver"))
    t.assert_refused("the ocx downloaded from")
    t.assert_out("is not the requested 0.7.1")
    t.no_entry()


@case(server=True)
def dl_below_floor_custom(t):
    t.configure(*t.dl("m-old"))
    t.assert_refused(BELOW_FLOOR)
    for advice in (
        "set OCX_EXECUTABLE",
        "put ocx 0.7.0 or newer on PATH",
        "set OCX_INSTALL_BINARY with OCX_INSTALL_BINARY_SHA256",
        "point OCX_INSTALL_DIST_URL at a manifest that lists 0.7.0 or newer",
    ):
        t.assert_out(advice)
    t.assert_reqs("/good/", 0)


@case(server=True)
def dl_below_floor_default(t):
    t.path = []
    t.configure()
    t.assert_refused(BELOW_FLOOR)
    t.assert_out("set OCX_INSTALL_BINARY with OCX_INSTALL_BINARY_SHA256")
    t.assert_no_reqs()
    t.expect(not Path(t.cache).exists(), "cache touched")


@case(server=True)
def dl_traversal_version(t):
    t.configure(*t.dl("m-good"), "-DOCX_INSTALL_VERSION=../x")
    t.assert_refused("the requested version '../x' is not a version")
    t.assert_no_reqs()


@case(server=True)
def dl_traversal_latest(t):
    t.configure(*t.dl("m-trav"))
    t.assert_refused("the version to download is not a version")
    t.assert_reqs("/good/", 0)


@case(server=True)
def dl_snapshot_contradiction(t):
    fake_sha = "ab" * 32
    # a copy of the module whose embedded snapshot also lists 0.7.0 for this target, with another sha256
    row = (
        f'{{"version":"0.7.0","channel":"stable","tag":"v0.7.0","target":"{t.target}",'
        f'"filename":"ocx-{t.target}.tar.gz","sha256":"{fake_sha}","url":"https://example.invalid/x.tar.gz"}},'
    )
    text = Path(t.module).read_text(encoding="utf-8")
    t.expect('"releases": [' in text, "sanity: no releases array in the snapshot")
    copy = t.dir / "ocx_snap.cmake"
    copy.write_text(text.replace('"releases": [', '"releases": [\n    ' + row, 1), encoding="utf-8", newline="\n")
    t.configure(*t.dl("m-good"), module=copy.as_posix())
    t.assert_refused(f"the embedded snapshot with {fake_sha}")
    t.assert_reqs("/good/", 0)
    t.no_entry()
    # the same copy with the true sha256 accepts the manifest
    copy.write_text(copy.read_text(encoding="utf-8").replace(fake_sha, t.fx.good_sha()), encoding="utf-8", newline="\n")
    t.configure(*t.dl("m-good"), module=copy.as_posix())
    t.assert_result(t.cached_bin(), "download")


def snapshot_copy(t, version, sha):
    """A copy of the module whose embedded snapshot also lists <version> for this target, with <sha>."""
    row = (
        f'{{"version":"{version}","channel":"stable","tag":"v0.7.0","target":"{t.target}",'
        f'"filename":"ocx-{t.target}.tar.gz","sha256":"{sha}","url":"https://example.invalid/x.tar.gz"}},'
    )
    text = Path(t.module).read_text(encoding="utf-8")
    copy = t.dir / "ocx_snap.cmake"
    copy.write_text(text.replace('"releases": [', '"releases": [\n    ' + row, 1), encoding="utf-8", newline="\n")
    return copy.as_posix()


@case(server=True)
def dl_snapshot_build_suffix(t):
    # a row '0.7.0+x' is the snapshot's 0.7.0: build metadata does not make a release unknown
    fake_sha = "ab" * 32
    module = snapshot_copy(t, "0.7.0", fake_sha)
    t.fx.manifest("m-suffix", [t.fx.row("good", version="0.7.0+x")], latest="0.7.0+x")
    t.configure(*t.dl("m-suffix"), module=module)
    t.assert_refused(f"the embedded snapshot with {fake_sha}")
    t.assert_reqs("/good/", 0)
    t.no_entry()


@case(server=True)
def dl_snapshot_binary_version(t):
    # the entry is keyed by the version the binary reports: a row of another name cannot reach a known release
    fake_sha = "ab" * 32
    reported = re.sub(r"\+.*$", "", t.canary_full)
    module = snapshot_copy(t, reported, fake_sha)
    t.fx.manifest("m-evil", [t.fx.row("good", version="0.7.0-evil")], latest="0.7.0-evil")
    t.configure(*t.dl("m-evil"), module=module)
    t.assert_refused(f"reports version {t.canary_full}")
    t.assert_out(f"the embedded snapshot lists with sha256 {fake_sha}")
    t.no_entry()
    t.no_staged_files()
    # the same row of an honest sha256 installs
    copy = Path(module)
    copy.write_text(copy.read_text(encoding="utf-8").replace(fake_sha, t.fx.good_sha()), encoding="utf-8", newline="\n")
    t.configure(*t.dl("m-evil"), module=module)
    t.assert_result(t.cached_bin(), "download")


@case(server=True)
def dl_latest_pointer(t):
    t.configure(*t.dl("m-latest"))
    t.assert_result(t.cached_bin(), "download")
    t.assert_reqs("/good/v0.7.0/", 1)
    t.assert_reqs("/good/v0.7.0-next.1/", 0)
    t.expect('"requested": "0.7.0"' in t.source_json(), "source.json: requested")
    t.configure(*t.dl("m-latest"), "-DOCX_INSTALL_VERSION=latest")  # not satisfied by the cache: only a download meets "latest"
    t.assert_ok()
    t.assert_out("source=download")


@case(server=True)
def dl_latest_next_pointer(t):
    t.configure(*t.dl("m-latest"), "-DOCX_INSTALL_VERSION=latest_next")
    t.assert_result(t.cached_bin(), "download")
    t.assert_reqs("/good/v0.7.0-next.1/", 1)
    t.assert_reqs("/good/v0.7.0/", 0)
    t.expect('"requested": "0.7.0-next.1"' in t.source_json(), "source.json: requested")


@case(server=True)
def dl_latest_next_null(t):
    t.configure(*t.dl("m-good"), "-DOCX_INSTALL_VERSION=latest_next")
    t.assert_refused("has no latest_next release")
    t.assert_reqs("/good/", 0)
    t.no_entry()


@case(server=True)
def dl_oversized_manifest(t):
    t.configure(*t.dl("m-big"))
    t.assert_refused("is larger than 1 MiB")
    t.assert_reqs("/good/", 0)
    t.no_staged_files()


@case(server=True)
def dl_schema2_manifest(t):
    t.configure(*t.dl("m-schema2"))
    t.assert_refused("is not valid JSON of schema 1")


@case(server=True)
def dl_bad_rows(t):
    for name in ("m-badsha", "m-badname", "m-badext"):
        t.configure(*t.dl(name))
        t.assert_refused("the manifest row for ocx 0.7.0")
    t.assert_reqs("/good/", 0)
    t.no_entry()


@case(server=True)
def dl_bad_segments(t):
    for name in ("m-tagdd", "m-tagslash", "m-tagq", "m-fnsub"):
        t.configure(*t.dl(name))
        t.assert_refused("not one path segment")
    t.assert_reqs("/good/", 0)
    t.no_entry()


@case(server=True)
def dl_bad_url_characters(t):
    base = t.fx.url
    for bad in (f"{base}/good;x", f'{base}/good"x', f"{base}/good x", f"{base}/good\\x"):
        t.env["OCX_INSTALL_MIRROR_URL"] = bad
        t.configure(*t.dl("m-good"))
        t.assert_refused("holds a character that a URL should not carry")
    t.env = {}
    t.configure(f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", f"-DOCX_INSTALL_DIST_URL={base}/m good.json")
    t.assert_refused("holds a character that a URL should not carry")
    t.assert_no_reqs()
    t.configure(*t.dl("m-urlsemi"))
    t.assert_refused("holds a character that a URL should not carry")
    t.assert_reqs("/good/", 0)


@case(server=True)
def dl_mirror_no_host(t):
    t.configure(*t.dl("m-good"), "-DOCX_INSTALL_MIRROR_URL=https:///x")
    t.assert_refused("has no host")
    t.assert_no_reqs()


@case(server=True)
def dl_mirror_fragment(t):
    t.configure(*t.dl("m-good"), f"-DOCX_INSTALL_MIRROR_URL={t.fx.url}/good#frag")
    t.assert_result(t.cached_bin(), "download")
    t.assert_reqs("/good/v0.7.0/", 1)


@case(server=True)
def dl_short_hex_manifest_name(t):
    # 'beef.json' is not a sha256 pin
    t.configure(f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", f"-DOCX_INSTALL_DIST_URL={t.fx.short_hex_manifest()}")
    t.assert_result(t.cached_bin(), "download")
    t.assert_out("checked by TLS alone")


@case(server=True)
def dl_stale_staging_wiped(t):
    stale = Path(t.root, ".staging", f"0.7.0-{t.target}")
    (stale / "dl").mkdir(parents=True)
    (stale / "stale").write_text("stale\n")
    t.configure(*t.dl("m-good"))
    t.assert_result(t.cached_bin(), "download")
    t.expect(not Path(t.entry(), "stale").exists(), "a stale staging file was installed")


@case(server=True)
def dl_two_targets(t):
    t.configure(*t.dl("m-twotarget"))
    t.assert_result(t.cached_bin(), "download")
    t.assert_reqs("/404/", 0)
    shutil.rmtree(t.cache, ignore_errors=True)
    t.configure(*t.dl("m-twotarget"), f"-DBOOT_ARGS=TRIPLE;{other_target()}")
    t.assert_refused("HTTP 404")
    t.assert_reqs("/404/", 1)


@case(server=True)
def dl_force(t):
    t.configure(*t.dl("m-good"))
    t.assert_result(t.cached_bin(), "download")
    marker = Path(t.entry(), "marker")
    marker.touch()
    t.fx.clear_log()
    t.configure(*t.dl("m-good"), "-DOCX_INSTALL_FORCE=ON")  # ON is not a truthy value of this knob
    t.assert_result(t.cached_bin(), "cache")
    t.expect(marker.exists(), "ON replaced the entry")
    t.assert_no_reqs()
    for label, extra in (("FORCE=1", "-DOCX_INSTALL_FORCE=1"), ("FORCE=Yes", "-DOCX_INSTALL_FORCE=Yes"), ("FORCE argument", "-DBOOT_ARGS=FORCE")):
        marker.touch()
        t.configure(*t.dl("m-good"), extra)
        t.assert_result(t.cached_bin(), "download")
        t.expect(not marker.exists(), f"{label} kept the entry")


@case(server=True)
def dl_parallel_configures(t):
    results = t.configure_many(2, *t.dl("m-good"))
    for number, (rc, out) in enumerate(results, 1):
        t.expect(rc == 0, f"configure {number} failed: {out[-300:]}")
    t.expect(sum(1 for p in Path(t.root, t.canary_full).iterdir()) == 1, "entry directory holds more than one target")
    entries = [p for p in Path(t.root).iterdir() if p.name[0].isdigit()]
    t.expect(len(entries) == 1, "more than one entry")
    staging = Path(t.root, ".staging")
    t.expect(not any(p.is_file() for p in staging.rglob("*")), "files left in staging")
    t.expect(any(re.search("source=(download|cache)", out) for _, out in results), "no result line")


@case(server=True)
def dl_bootstrap_off_no_contact(t):
    t.configure(*t.dl("m-good"), "-DOCX_BOOTSTRAP=OFF")
    t.assert_refused("OCX_BOOTSTRAP=OFF forbids the download")
    t.assert_no_reqs()


@case(server=True)
def dl_no_permission_no_contact(t):
    t.configure(*t.dl("m-good"), "-DMODE=lazy")
    t.assert_refused("no usable ocx found")
    t.assert_no_reqs()


@case(server=True)
def dl_second_ensure_other_binary(t):
    # the handshake is never memoised by path
    t.configure("-DMODE=twice", f"-DOCX_INSTALL_CA_BUNDLE={t.fx.ca}", f"-DOCX_INSTALL_DIST_URL={t.fx.mf('m-good')}", f"-DSECOND_URL={t.fx.mf('m-wrongver')}")
    t.assert_refused("the ocx downloaded from")
    t.assert_out("ocx 0.6.8 is below 0.7.0")
    t.assert_no_out("SECOND exe")


@case(server=True)
def dl_timeout_seam_injection(t):
    # a ';' must not add TLS_VERIFY OFF
    t.configure(f"-DOCX_INSTALL_DIST_URL={t.fx.mf('m-good')}", "-D__OCX_DOWNLOAD_TIMEOUT=30;TLS_VERIFY;OFF")
    t.assert_refused("is not a number of seconds")
    t.assert_no_reqs()
    t.no_entry()


@case(server=True)
def dl_replaces_damaged(t):
    t.configure(*t.dl("m-good"))
    t.assert_ok()
    with open(t.cached_bin(), "ab") as handle:
        handle.write(b"junk\n")
    t.configure(*t.dl("m-good"))
    t.assert_result(t.cached_bin(), "download")
    t.expect(t.sha(t.cached_bin()) == t.sha(t.canary), "the damaged entry was kept")
