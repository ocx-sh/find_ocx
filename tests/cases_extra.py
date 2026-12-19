# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""Tests added with the rewrite: contract drift, the www-setup knob parity and the dist tooling's view of the module."""

import importlib.util
import json
import re
import tomllib
from pathlib import Path

from harness import HERE, REPO, case, posix

PRINT_CONTRACT = posix(HERE / "projects" / "print_contract.cmake")

# What the module reads of the ocx contract: `errors`, the six commands, the three report roots.
EXPECTED_KEYS = {
    "errors",
    "commands/version",
    "commands/status",
    "commands/env",
    "commands/exec",
    "commands/package env",
    "commands/package exec",
    "reports/VersionData",
    "reports/StatusReport",
    "reports/EnvVars",
}


@case()
def drift_contract_table_equals_the_binary(t):
    """The module's table, read from the module, equals the bound canary's `version` output."""
    t.rc, t.out = t._run([str(t.cfg.cmake), f"-DOCX_CMAKE={t.module}", "-P", PRINT_CONTRACT])
    t.assert_ok()
    table = dict(re.findall(r"CONTRACT (.+)=(\d+)", t.out))
    t.expect(set(table) == EXPECTED_KEYS, f"the module's table names {sorted(table)}")
    contract = json.loads(t.cfg.canary_json())["contract"]
    for key, want in table.items():
        node = contract
        for part in key.split("/"):
            node = node.get(part, {}) if isinstance(node, dict) else {}
        t.expect(node == int(want), f"{key}: the module needs {want}, the canary reports {node}")
    floor = re.search(r"FLOOR (\S+)", t.out)
    t.expect(floor is not None and floor.group(1) == "0.7.0", "the floor is not 0.7.0")


# Each knob of the vendored www-setup list: honoured (named in a read of ocx.cmake) or ignored (named nowhere in it).
HONOURED = {
    "OCX_INSTALL_VERSION": "knob",
    "OCX_INSTALL_DIST_URL": "knob",
    "OCX_INSTALL_MIRROR_URL": "knob",
    "OCX_INSTALL_CA_BUNDLE": "knob",
    "OCX_INSTALL_FORCE": "knob",
    "OCX_EXTRA_CA_CERTS": "knob",
    "OCX_BINARY_PIN": "env",
    "PATH": "env",
    "XDG_CACHE_HOME": "env",
    "HOME": "env",
    "LOCALAPPDATA": "env",
}
IGNORED = {
    # the installer's own switches: the module prints nothing, edits no PATH, has no smoke-test switch
    "OCX_INSTALL_QUIET": "the module prints through message(); ocx calls get OCX_QUIET=0 pinned where they read JSON",
    "OCX_INSTALL_PRINT_PATH": "the module sets ocx_EXECUTABLE instead of printing a path",
    "OCX_INSTALL_NO_SMOKETEST": "the handshake always runs: it decides whether a binary is usable",
    "OCX_INSTALL_DOWNLOADER": "file(DOWNLOAD) is the only downloader",
    "OCX_INSTALL_REPO": "URLs come from the manifest",
    "OCX_INSTALL_NO_SETUP": "the module never runs `ocx self setup`",
    "OCX_NO_MODIFY_PATH": "the module edits no PATH or profile",
    "GITHUB_PATH": "the module writes nothing outside its cache",
    # the Rust setter; the CMake form is ocx_bootstrap(FORCE), checked below
    "with_force": "the CMake form is ocx_bootstrap(FORCE) and OCX_INSTALL_FORCE",
    # the Windows spelling of PATH: CMake reads ENV{PATH} case-insensitively there
    "Path": "ENV{PATH} is case-insensitive on Windows",
    # session settings: the module reads none of them and every ocx call inherits the environment
    "OCX_HOME": "inherited by every ocx call",
    "OCX_MANAGED_CONFIG": "inherited by every ocx call",
    "OCX_OFFLINE": "inherited by every ocx call",
    "OCX_FROZEN": "inherited by every ocx call",
    "OCX_PATCHES": "inherited by every ocx call",
    "OCX_PATCH_SNAPSHOT": "inherited by every ocx call",
    "OCX_REMOTE": "inherited by every ocx call",
    "OCX_BLOB_DIR": "inherited by every ocx call",
    "OCX_BLOB_CACHE_DIR": "inherited by every ocx call",
    "OCX_ALLOW_YANKED": "dropped from the environment of ocx calls until ocx_policy() exists",
    "OCX_DEFAULT_REGISTRY": "inherited by every ocx call",
    "OCX_TELEMETRY": "inherited by every ocx call",
    # proxies: libcurl behind file(DOWNLOAD) reads them, the module does not
    "HTTPS_PROXY": "read by libcurl, not by the module",
    "https_proxy": "read by libcurl, not by the module",
    "ALL_PROXY": "read by libcurl, not by the module",
    "all_proxy": "read by libcurl, not by the module",
    "NO_PROXY": "read by libcurl, not by the module",
    "no_proxy": "read by libcurl, not by the module",
}


def module_code():
    """ocx.cmake without its rst block and without comment lines."""
    text = Path(REPO / "ocx.cmake").read_text(encoding="utf-8")
    text = text.split("#]=]", 1)[1]
    return "\n".join(line for line in text.splitlines() if not line.lstrip().startswith("#"))


@case(once=True)
def knob_parity_with_www_setup(t):
    with open(HERE / "fixtures" / "www-setup-knobs.toml", "rb") as handle:
        names = [entry["name"] for entry in tomllib.load(handle)["knob"]]
    t.expect(len(names) == len(set(names)), "a knob is listed twice in the vendored list")
    classed = set(HONOURED) | set(IGNORED)
    t.expect(not set(HONOURED) & set(IGNORED), f"classed both ways: {sorted(set(HONOURED) & set(IGNORED))}")
    t.expect(set(names) <= classed, f"knobs with no class here: {sorted(set(names) - classed)}")
    t.expect(classed <= set(names), f"classes for knobs the vendored list lacks: {sorted(classed - set(names))}")
    code = module_code()
    for name, how in HONOURED.items():
        read = re.search(rf"__ocx_knob\(\w+ {re.escape(name)}\)", code) if how == "knob" else re.search(rf"ENV\{{{re.escape(name)}\}}", code)
        t.expect(read is not None, f"{name} is classed honoured but ocx.cmake never reads it")
    for name in IGNORED:
        t.expect(re.search(rf"(?<![A-Za-z0-9_]){re.escape(name)}(?![A-Za-z0-9_])", code) is None, f"{name} is classed ignored but ocx.cmake names it")
    t.expect("arg_FORCE" in code and re.search(r"cmake_parse_arguments\(PARSE_ARGV 0 arg \"FORCE\"", code) is not None, "ocx_bootstrap(FORCE) is gone")


def load_update_dist():
    spec = importlib.util.spec_from_file_location("update_dist", REPO / "scripts" / "update_dist.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


@case(once=True)
def dist_snapshot_matches_update_dist(t):
    # The embedded snapshot must still match update_dist.py's own patterns.
    update = load_update_dist()
    text = update.read(REPO / "ocx.cmake")
    t.expect(bool(update.pin_of(text)), "no pin")
    snapshot = update.embedded_snapshot(text)
    t.expect(bool(snapshot["latest"]["version"]), "no latest")
    update.snapshot_span(text)


@case(once=True)
def module_version_line(t):
    text = Path(REPO / "ocx.cmake").read_text(encoding="utf-8")
    t.expect(re.search(r'(?m)^set\(__OCX_MODULE_VERSION "[^"]*"\)$', text) is not None, "the __OCX_MODULE_VERSION line changed shape")


@case(server=True, once=True)
def diag_tls_probe(t):
    """Temporary: prints what file(DOWNLOAD) says about the fixture certificate, then fails on purpose."""
    import subprocess as sp
    url = t.fx.mf("m-good")
    t.rc, t.out = t._run([str(t.cfg.cmake), f"-DCA={t.fx.ca}", f"-DURL={url}", f"-DOUT={t.p('cwd')}", "-P", posix(HERE / "projects" / "tls_probe.cmake")])
    ssl_text = sp.run([t.fx._openssl(), "x509", "-in", t.fx.ca, "-noout", "-text"], capture_output=True, text=True).stdout
    t.check("diagnosis follows\n" + t.out + "\nOPENSSL x509:\n" + ssl_text[:1800] + "\nopenssl: " + sp.run([t.fx._openssl(), "version"], capture_output=True, text=True).stdout)
