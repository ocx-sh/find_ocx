# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""CTest driver library for the module tests (not shipped).

A case is a function `fn(t)` registered with `@case(...)`; `run.py` lists the
cases for CMakeLists.txt and runs one per CTest test. Every test owns its
directory, its cache root, its server on an ephemeral port and a scrubbed
environment, so `ctest -j` is safe. Standard library only.
"""

import hashlib
import http.server
import io
import json
import os
import platform
import re
import shutil
import socketserver
import ssl
import stat
import subprocess
import sys
import tarfile
import threading
import time
import tomllib
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
WINDOWS = sys.platform == "win32"
MACOS = sys.platform == "darwin"
LINUX = sys.platform.startswith("linux")
OS_NAME = "windows" if WINDOWS else "macos" if MACOS else "linux"
EXE = "ocx.exe" if WINDOWS else "ocx"
# Own session per command (macOS: a timed-out execute_process can hang up the whole process group, here ctest's, task's and the runner's).
NEW_SESSION = {"start_new_session": True}

# Every environment variable the module or ocx reads. None of them reaches a test unless it sets it.
SCRUBBED_PREFIXES = ("OCX_", "__OCX")
KEPT_WINDOWS = (
    "SYSTEMROOT",
    "SYSTEMDRIVE",
    "WINDIR",
    "COMSPEC",
    "PATHEXT",
    "PROCESSOR_ARCHITECTURE",
    "NUMBER_OF_PROCESSORS",
    "PROGRAMDATA",
    "PROGRAMFILES",
    "PROGRAMFILES(X86)",
    "COMMONPROGRAMFILES",
)

CASES = []

# A leftover .ocx (links into a store that is gone) in a fixture directory must not reach a copy.
IGNORE_STRAY = shutil.ignore_patterns(".ocx")


def system_path():
    """The directories every test PATH ends with: nothing there is an ocx."""
    if WINDOWS:
        root = os.environ.get("SystemRoot", r"C:\Windows")
        return [os.path.join(root, "System32"), root]
    return ["/usr/bin", "/bin"]


class Skip(Exception):
    """The case does not apply on this platform; the reason goes to the log."""


def case(*, server=False, once=False, skip=None, name=None, needs=""):
    """Registers a case. `once`: runs once per ctest run, not once per CMake binary.
    `skip`: {"windows": reason, ...} for the platforms the case cannot run on.
    `needs`: "warm" (the case reads the warm package store, a CTest fixture), "cold" (it downloads
    packages into a store of its own, so CTest gives it a longer limit), "fake" (it copies the compiled ocx
    stand-in, a CTest fixture); joined with "+"."""

    def wrap(fn):
        CASES.append(
            {
                "name": name or fn.__name__,
                "fn": fn,
                "server": server,
                "once": once,
                "skip": skip or {},
                "needs": needs,
            }
        )
        return fn

    return wrap


def posix(path):
    return Path(path).as_posix()


def host_target():
    machine = platform.machine().lower()
    arch = "aarch64" if machine in ("arm64", "aarch64") else "x86_64"
    if WINDOWS:
        return f"{arch}-pc-windows-gnullvm"
    if MACOS:
        return f"{arch}-apple-darwin"
    return f"{arch}-unknown-linux-musl"


def other_target():
    """A release target that is not this host's."""
    host = host_target()
    return host.replace("x86_64", "aarch64", 1) if host.startswith("x86_64") else host.replace("aarch64", "x86_64", 1)


def sha256_file(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def sha256_bytes(data):
    return hashlib.sha256(data).hexdigest()


class Config:
    """What the CTest registration hands to one run."""

    def __init__(self, args):
        self.cmake = Path(args.cmake) if args.cmake else None
        self.canary = posix(args.canary)
        self.previous = posix(args.previous)
        self.ninja = posix(args.ninja) if args.ninja else None
        self.workroot = Path(args.workdir).resolve()
        self.label = args.label
        self.cmake_version = args.cmake_version or ""
        self.warm = posix(args.warm) if getattr(args, "warm", None) else None
        self.fake = posix(args.fake) if getattr(args, "fake", None) else None
        self.keep = bool(os.environ.get("OCX_TEST_KEEP"))
        self.module = posix(REPO / "ocx.cmake")
        self.canary_doc = None

    def canary_json(self):
        """`ocx --format json version` of the canary, run in a scratch home with no OCX_* variable."""
        if self.canary_doc is None:
            scratch = self.workroot / "version-home"
            scratch.mkdir(parents=True, exist_ok=True)
            env = {"PATH": os.pathsep.join(system_path()), "HOME": str(scratch), "OCX_HOME": str(scratch / ".ocx"), "OCX_QUIET": "0"}
            for key in KEPT_WINDOWS:
                if key in os.environ:
                    env[key] = os.environ[key]
            if WINDOWS:
                env["USERPROFILE"] = str(scratch)
            self.canary_doc = subprocess.run(
                [self.canary, "--format", "json", "version"], env=env, capture_output=True, text=True, check=True, timeout=60, **NEW_SESSION
            ).stdout
        return self.canary_doc

    @property
    def canary_full(self):
        return json.loads(self.canary_json())["version"]

    @property
    def canary_core(self):
        return re.sub(r"[-+].*$", "", self.canary_full)


class Server(http.server.ThreadingHTTPServer):
    """A request that sleeps (the /slow/ path) must not hold up the end of the test."""

    daemon_threads = True
    block_on_close = False

    def server_bind(self):
        # HTTPServer.server_bind asks for the host's FQDN, a reverse lookup that takes 30 s on a macOS runner.
        socketserver.TCPServer.server_bind(self)
        self.server_name, self.server_port = "localhost", self.server_address[1]


class Fixture:
    """HTTPS plus plain HTTP on 127.0.0.1, ephemeral ports, a certificate made for this test only.

    Archives and manifests are built on first use: gzip of the canary costs a second.
    Special paths: /404/*, /500/*, /429/*, /408/* answer that status; /slow/* waits 6 s;
    /flaky/<p> answers 503 once per path and query, then serves <p>; /redir/<p> redirects to
    plain http; /redirs/<p> redirects to https; /redirf/<p> redirects to ftp (no listener). Everything else is a file below the fixture root.
    """

    def __init__(self, t):
        self.t = t
        self.root = t.dir / "srv" / "root"
        self.root.mkdir(parents=True)
        self.absdir = t.dir / "srv" / "abs-target"
        self.absdir.mkdir(parents=True)
        self.log = []
        self.lock = threading.Lock()
        self.seen = set()
        self.digests = {}
        self.ca = posix(t.dir / "srv" / "cert.pem")
        self._make_certificate()
        self.plain = Server(("127.0.0.1", 0), self._handler("http"))
        self.tls = Server(("127.0.0.1", 0), self._handler("https"))
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(self.ca, posix(t.dir / "srv" / "key.pem"))
        self.tls.socket = context.wrap_socket(self.tls.socket, server_side=True)
        for srv in (self.plain, self.tls):
            threading.Thread(target=srv.serve_forever, daemon=True).start()
        self.http_port = self.plain.server_address[1]
        self.https_port = self.tls.server_address[1]
        # Schannel (CMake 3.25's curl on Windows) does not match an IP address against the certificate's IP
        # SAN, so the TLS side is addressed by name there; the server still listens on 127.0.0.1 only.
        self.host = "localhost" if os.name == "nt" else "127.0.0.1"
        self.url = f"https://{self.host}:{self.https_port}"
        self.target = host_target()
        self.dirname = f"ocx-{self.target}"
        self.fname = f"{self.dirname}.tar.gz"
        self.canary_bytes = None

    def close(self):
        for srv in (self.plain, self.tls):
            srv.shutdown()
            srv.server_close()

    # --- certificate: the openssl CLI, found on PATH or next to Git for Windows ---
    def _openssl(self):
        found = shutil.which("openssl")
        if found:
            return found
        git = shutil.which("git")
        candidates = [Path(r"C:\Program Files\Git\usr\bin\openssl.exe")]
        if git:
            candidates.insert(0, Path(git).resolve().parent.parent / "usr" / "bin" / "openssl.exe")
        for candidate in candidates:
            if candidate.is_file():
                return str(candidate)
        raise RuntimeError("fixture: no openssl CLI on PATH and none next to Git for Windows")

    def _make_certificate(self):
        srv = self.t.dir / "srv"
        conf = srv / "cert.cnf"
        conf.write_text(
            "[req]\ndistinguished_name=dn\nx509_extensions=v3\nprompt=no\n"
            "[dn]\nCN=localhost\n"
            "[v3]\nsubjectAltName=DNS:localhost,IP:127.0.0.1\nbasicConstraints=critical,CA:TRUE\nextendedKeyUsage=serverAuth\n",
            encoding="ascii",
        )
        result = subprocess.run(
            [
                self._openssl(), "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                "-keyout", posix(srv / "key.pem"), "-out", self.ca, "-days", "2",
                "-config", posix(conf),
            ],
            capture_output=True,
            text=True,
            timeout=120,
            **NEW_SESSION,
        )
        if result.returncode != 0:
            raise RuntimeError(f"fixture: openssl failed: {result.stderr}")

    # --- server ---
    def _handler(self, scheme):
        fixture = self

        class Handler(http.server.BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"

            def log_message(self, *args):
                pass

            def reply(self, code, body=b"", extra=()):
                self.send_response(code)
                self.send_header("Content-Length", str(len(body)))
                self.send_header("Connection", "close")
                for key, value in extra:
                    self.send_header(key, value)
                self.end_headers()
                self.wfile.write(body)

            def do_GET(self):
                with fixture.lock:
                    fixture.log.append(f"{scheme} {self.path}")
                path = self.path.split("?", 1)[0]
                try:
                    first = path.split("/")[1] if path.startswith("/") else ""
                    if first in ("404", "500", "429", "408"):
                        return self.reply(int(first), b"no")
                    if first == "flaky":
                        with fixture.lock:
                            again = self.path in fixture.seen
                            fixture.seen.add(self.path)
                        if not again:
                            return self.reply(503, b"warming up")
                        path = path[len("/flaky"):]
                    if first == "slow":
                        self.send_response(200)
                        self.send_header("Content-Length", "4")
                        self.end_headers()
                        self.wfile.flush()
                        time.sleep(6)
                        self.wfile.write(b"late")
                        return
                    if first == "redir":
                        target = f"http://127.0.0.1:{fixture.http_port}{path[len('/redir'):]}"
                        return self.reply(302, b"", [("Location", target)])
                    if first == "redirf":
                        return self.reply(302, b"", [("Location", f"ftp://127.0.0.1:1{path[len('/redirf'):]}")])
                    if first == "redirs":
                        target = f"https://{fixture.host}:{fixture.https_port}{path[len('/redirs'):]}"
                        return self.reply(302, b"", [("Location", target)])
                    root = os.path.realpath(fixture.root)
                    full = os.path.realpath(os.path.join(root, path.lstrip("/")))
                    if not full.startswith(root + os.sep) or not os.path.isfile(full):
                        return self.reply(404, b"missing")
                    with open(full, "rb") as handle:
                        self.reply(200, handle.read())
                except (BrokenPipeError, ConnectionResetError, ssl.SSLError):
                    pass

        return Handler

    def requests(self, pattern):
        with self.lock:
            return sum(1 for line in self.log if re.search(pattern, line))

    def any_request(self):
        with self.lock:
            return self.log[0] if self.log else None

    def clear_log(self):
        with self.lock:
            self.log.clear()

    # --- archives ---
    def _canary(self):
        if self.canary_bytes is None:
            self.canary_bytes = Path(self.t.cfg.canary).read_bytes()
        return self.canary_bytes

    @staticmethod
    def _tar_gz(path, members):
        """members: (name, kind, payload); kind is dir, file, link (symbolic) or hard."""
        path.parent.mkdir(parents=True, exist_ok=True)
        with tarfile.open(path, "w:gz", compresslevel=1) as archive:
            for name, kind, payload in members:
                info = tarfile.TarInfo(name)
                info.mtime = 1_700_000_000
                if kind == "dir":
                    info.type, info.mode = tarfile.DIRTYPE, 0o755
                    archive.addfile(info)
                elif kind in ("link", "hard"):
                    info.type = tarfile.SYMTYPE if kind == "link" else tarfile.LNKTYPE
                    info.linkname, info.mode = payload, 0o777
                    archive.addfile(info)
                else:
                    info.size, info.mode = len(payload), 0o755
                    archive.addfile(info, io.BytesIO(payload))

    def archive(self, scenario):
        """Builds the archive of a scenario once; returns its sha256. Served at /<scenario>/v0.7.0/<file>."""
        if scenario in self.digests:
            return self.digests[scenario]
        d, exe = self.dirname, EXE
        absdir = posix(self.absdir)
        canary = self._canary
        previous = lambda: Path(self.t.cfg.previous).read_bytes()
        members = {
            "good": lambda: [(d + "/", "dir", None), (f"{d}/{exe}", "file", canary())],
            "dotdot": lambda: members["good"]() + [("../evil", "file", b"evil")],
            "abs": lambda: members["good"]() + [(absdir + "/evil-abs", "file", b"evil")],
            "symlink": lambda: [(d + "/", "dir", None), (f"{d}/{exe}", "link", "/bin/sh")],
            "nomember": lambda: [(d + "/", "dir", None), (d + "/README", "file", b"no binary here")],
            "wrongver": lambda: [(d + "/", "dir", None), (f"{d}/{exe}", "file", previous())],
            # a symlink out of staging and a member written through it; no name is absolute or has '..'
            "xp": lambda: members["good"]() + [("lnk", "link", absdir), ("lnk/evil-link", "file", b"evil")],
            # a hard link to a file outside staging; CMake 3.25 would extract it as given, then chmod it
            "hardlink": lambda: members["good"]() + [(d + "/hl", "hard", absdir + "/hl-target")],
            "dotbs": lambda: members["good"]() + [("..\\evil", "file", b"evil")],
            "semi": lambda: members["good"]() + [(d + "/a;b", "file", b"x")],
        }
        path = self.root / scenario / "v0.7.0" / self.fname
        if scenario == "tampered":
            data = self.archive_bytes("good") + b"\0"
            path.parent.mkdir(parents=True)
            path.write_bytes(data)
            self.digests[scenario] = self.archive("good")  # advertised with the good hash
            return self.digests[scenario]
        if scenario == "zipflat":
            zname = f"{d}.zip"
            path = self.root / scenario / "v0.7.0" / zname
            path.parent.mkdir(parents=True)
            with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED, compresslevel=1) as archive:
                info = zipfile.ZipInfo(exe, (2023, 1, 1, 0, 0, 0))
                info.external_attr = 0o755 << 16
                archive.writestr(info, canary())
        elif scenario == "nottar":
            path.parent.mkdir(parents=True)
            path.write_bytes(b"this is not an archive\n")
        else:
            self._tar_gz(path, members[scenario]())
        self.digests[scenario] = sha256_file(path)
        return self.digests[scenario]

    def archive_bytes(self, scenario):
        self.archive(scenario)
        return (self.root / scenario / "v0.7.0" / self.fname).read_bytes()

    def next_copy(self):
        """The good archive again under the second tag, for latest_next."""
        self.archive("good")
        shutil.copytree(self.root / "good" / "v0.7.0", self.root / "good" / "v0.7.0-next.1")

    # --- manifests ---
    def row(self, scenario, version="0.7.0", tag="v0.7.0", filename=None, digest=None, url=None, target=None):
        filename = filename or self.fname
        return {
            "version": version,
            "channel": "stable",
            "tag": tag,
            "target": target or self.target,
            "filename": filename,
            "sha256": digest or self.archive(scenario),
            "url": url or f"{self.url}/{scenario}/{tag}/{filename}",
        }

    def manifest(self, name, rows, latest="0.7.0", latest_next=None, schema=1, pad=0):
        doc = {
            "schema": schema,
            "latest": {"version": latest, "channel": "stable"} if latest else None,
            "latest_next": {"version": latest_next, "channel": "next"} if latest_next else None,
            "releases": rows,
        }
        text = json.dumps(doc, indent=1) + (" " * pad)
        (self.root / f"{name}.json").write_bytes(text.encode())
        return text

    def good_sha(self):
        return self.archive("good")

    def mf(self, name):
        """URL of a fixture manifest, built on first use. Names: m-good, m-<scenario>, and the specials below."""
        path = self.root / f"{name}.json"
        if not path.exists():
            self._build_manifest(name)
        return f"{self.url}/{name}.json"

    def _build_manifest(self, name):
        row = self.row
        base, fname = self.url, self.fname
        simple = {"good", "dotdot", "abs", "symlink", "nomember", "wrongver", "tampered", "xp", "hardlink", "dotbs", "semi", "nottar"}
        if name.startswith("m-") and name[2:] in simple:
            self.manifest(name, [row(name[2:])])
        elif name == "m-zipflat":
            self.manifest(name, [row("zipflat", filename=f"{self.dirname}.zip")])
        elif name == "m-latest":
            self.next_copy()
            self.manifest(name, [row("good"), row("good", version="0.7.0-next.1", tag="v0.7.0-next.1")], latest_next="0.7.0-next.1")
        elif name == "m-trav":
            self.manifest(name, [row("good")], latest="../x")
        elif name == "m-big":
            self.manifest(name, [row("good")], pad=1024 * 1024 + 1)
        elif name == "m-badsha":
            self.manifest(name, [row("good", digest="ABC" + "0" * 61)])
        elif name == "m-badname":
            self.manifest(name, [row("good", filename="../x.tar.gz")])
        elif name == "m-badext":
            self.manifest(name, [row("good", filename="ocx.rar")])
        elif name == "m-ver":
            # row version above the archive's real version; the tag still names the archive's directory
            self.manifest(name, [row("good", version="0.7.1")], latest="0.7.1")
        elif name == "m-tagdd":
            self.manifest(name, [row("good", tag="..")])
        elif name == "m-tagslash":
            self.manifest(name, [row("good", tag="a/b")])
        elif name == "m-tagq":
            self.manifest(name, [row("good", tag="v1?x=1")])
        elif name == "m-fnsub":
            self.manifest(name, [row("good", filename="sub/x.tar.gz")])
        elif name == "m-userrow":
            self.manifest(name, [row("good", url=f"https://bob:s3cr3tpw@{self.host}:{self.https_port}/good/v0.7.0/{fname}")])
        elif name == "m-userrow2":
            self.manifest(name, [row("good", url=f"https://bob:hunter/2secret@{self.host}:{self.https_port}/good/v0.7.0/{fname}")])
        elif name == "m-urlsemi":
            self.manifest(name, [row("good", url=f"{base}/good/v0.7.0/{fname};x")])
        elif name == "m-twotarget":
            # the first row is for another target and points at a 404: only the target match skips it
            self.manifest(name, [row("good", target=other_target(), url=f"{base}/404/v0.7.0/{fname}"), row("good")])
        elif name == "m-httprow":
            self.manifest(name, [row("good", url=f"http://{self.host}:{self.https_port}/good/v0.7.0/{fname}")])
        elif name == "m-old":
            self.manifest(name, [row("good", version="0.6.6", tag="v0.6.6")], latest="0.6.6")
        elif name == "m-schema2":
            self.manifest(name, [row("good")], schema=2)
        elif name == "m-hashed":
            self.manifest(name, [row("good")])
        else:
            raise KeyError(f"fixture: no manifest named {name}")

    def hashed_manifest(self, changed=False):
        """URL of the good manifest under its own sha256 name; `changed` serves other bytes under that name."""
        text = self.manifest("m-hashed", [self.row("good")])
        digest = sha256_bytes(text.encode())
        directory = "hashed-bad" if changed else "hashed"
        (self.root / directory).mkdir(exist_ok=True)
        body = text.replace("stable", "stablf", 1) if changed else text
        (self.root / directory / f"{digest}.json").write_bytes(body.encode())
        return f"{self.url}/{directory}/{digest}.json"

    def short_hex_manifest(self):
        """The good manifest under a name that looks like a hash but is not a sha256 pin."""
        text = self.manifest("m-good", [self.row("good")])
        (self.root / "beef.json").write_bytes(text.encode())
        return f"{self.url}/beef.json"


class T:
    """One test: its directory, its environment, configure and script runs, and the assertions."""

    def __init__(self, cfg, name, needs=""):
        self.cfg = cfg
        self.name = name
        self.dir = (cfg.workroot / f"{name}-{cfg.label}").resolve()
        if self.dir.exists():
            shutil.rmtree(self.dir, ignore_errors=True)
        for sub in ("bin", "home", "other", "cwd", "tmp"):
            (self.dir / sub).mkdir(parents=True)
        self.home = posix(self.dir / "home")
        self.cache = posix(self.dir / "cache")
        self.root = f"{self.cache}/find_ocx/v1"
        self.target = host_target()
        self.canary = cfg.canary
        self.previous = cfg.previous
        self.canary_full = cfg.canary_full
        self.canary_core = cfg.canary_core
        self.module = cfg.module
        self.proj = posix(HERE / "projects" / "probe")
        self.script_file = posix(HERE / "projects" / "script.cmake")
        self.path = [posix(self.dir / "bin")]  # directories ahead of the system ones
        self.system_path = system_path()
        self.env = {}
        self.failed = []
        self.rc = None
        self.out = ""
        self.fx = None
        self.built = 0
        # project cases: a source tree, a fixture project, the store every ocx process uses
        self.src = posix(self.dir / "src")
        self.prj = posix(self.dir / "proj")
        self.ocx = cfg.canary
        self.ocx_home = None
        self.python = posix(sys.executable)
        self.allowed_warnings = []
        self.answers = 0
        self.needs = needs.split("+")
        self.norm_slashes = False
        self.brc = None
        self.bout = self.berr = ""

    # --- paths and files ---
    def p(self, *parts):
        return posix(self.dir.joinpath(*parts))

    def exe(self, *parts):
        """Path of an ocx[.exe] below the test directory."""
        return posix(self.dir.joinpath(*parts) / EXE)

    def link_ocx(self, directory, src=None):
        """Makes <test dir>/<directory>/ocx[.exe] a link to src (the canary), or a copy where links need privilege."""
        src = src or self.canary
        target = self.dir / directory / EXE
        target.parent.mkdir(parents=True, exist_ok=True)
        if not WINDOWS:
            os.symlink(src, target)
        else:
            shutil.copy2(src, target)
        return posix(target)

    def copy_ocx(self, dest, src=None):
        dest = Path(dest)
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src or self.canary, dest)
        return posix(dest)

    def write(self, rel, text="", mode=None):
        path = self.dir / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")
        if mode:
            path.chmod(mode)
        return posix(path)

    def stand_in(self, rel, *, log=None, envlog=False, marker=None, forward=None, rules=()):
        """Copies the compiled stand-in (tests/ocxfake.c) to <dir>/<rel> (.exe on Windows) with its <path>.conf
        beside it, and returns the path. `rules`: (glob over the joined arguments, answer) pairs, see `answer`."""
        if "fake" not in self.needs:
            raise RuntimeError("a case that copies the stand-in declares needs='fake' (a CTest fixture builds it first)")
        if not self.cfg.fake or not Path(self.cfg.fake).is_file():
            raise RuntimeError(f"the stand-in executable is missing ({self.cfg.fake}); run the fake_ocx/setup fixture first")
        if WINDOWS and not rel.endswith(".exe"):
            rel += ".exe"
        path = self.dir / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(self.cfg.fake, path)
        lines = []
        if log:
            lines.append(f"log={log}")
        if envlog:
            lines.append("envlog=1")
        if marker:
            lines.append(f"marker={marker}")
        if forward:
            lines.append(f"forward={forward}")
        for glob, (out, err, code, sleep) in rules:
            lines.append(f"rule={glob}\t{out}\t{err}\t{code}\t{sleep}")
        Path(str(path) + ".conf").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
        return posix(path)

    def fake(self, rel, stdout="", stderr="", code=0, marker=None):
        """A stand-in for ocx that answers every call with fixed text and an exit code (and creates `marker`)."""
        return self.stand_in(rel, marker=marker, rules=[("*", self.answer(stdout, stderr, code))])

    def sha(self, path):
        return sha256_file(path)

    def cached_bin(self, full=None, target=None):
        return f"{self.root}/{full or self.canary_full}/{target or self.target}/{EXE}"

    def entry(self):
        return f"{self.root}/{self.canary_full}/{self.target}"

    # --- environment and runs ---
    def environment(self, extra=None):
        base = {
            "PATH": os.pathsep.join(self.path + self.system_path),
            "HOME": self.home,
            "OCX_BOOTSTRAP_CACHE": self.cache,
            "TMP": posix(self.dir / "tmp"),
            "TEMP": posix(self.dir / "tmp"),
            "TMPDIR": posix(self.dir / "tmp"),
            "PYTHONUTF8": "1",
        }
        if WINDOWS:
            for key in KEPT_WINDOWS:
                for name in (key, key.title()):
                    if name in os.environ:
                        base[key] = os.environ[name]
                        break
            base["USERPROFILE"] = self.home
            base["LOCALAPPDATA"] = posix(self.dir / "home" / "AppData" / "Local")
            base["APPDATA"] = posix(self.dir / "home" / "AppData" / "Roaming")
        if self.ocx_home:
            base["OCX_HOME"] = str(self.ocx_home)
        base.update(self.env)
        if extra:
            base.update(extra)
        # an empty value in env/extra means "set to empty", never "inherit"
        return base

    def gate(self):
        """The configure gate, spelled for this CMake line (CMK-CORE-01)."""
        parts = self.cfg.cmake_version.split(".")
        major_minor = (int(parts[0]), int(parts[1])) if len(parts) >= 2 else (0, 0)
        return "-Werror=author" if major_minor >= (4, 4) else "-Werror=dev"

    def _run(self, cmd, cwd=None, extra_env=None, timeout=600):
        result = subprocess.run(
            cmd,
            cwd=str(cwd or self.dir / "cwd"),
            env=self.environment(extra_env),
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            timeout=timeout,
            **NEW_SESSION,
        )
        return result.returncode, result.stdout.decode("utf-8", "replace").replace("\r\n", "\n")

    def configure_cmd(self, args, build="build", module=None, project=None):
        cmd = [str(self.cfg.cmake), self.gate(), "--log-level=VERBOSE", "-G", "Ninja"]
        cmd += [f"-DCMAKE_MAKE_PROGRAM={self.cfg.ninja}", "-S", project or self.proj, "-B", self.p(build)]
        if project is None:  # the probe project includes the module under test; others take no such variable
            cmd += [f"-DOCX_CMAKE={module or self.module}"]
        return cmd + list(args)

    def configure(self, *args, build="build", module=None, project=None):
        """Configures the probe project; sets rc and out."""
        shutil.rmtree(self.dir / build, ignore_errors=True)
        self.rc, self.out = self._run(self.configure_cmd(args, build, module, project))
        self._warnings()
        return self

    def configure_many(self, count, *args, rounds_env=None):
        """Starts `count` configures at once against the same cache; returns their (rc, out) pairs."""
        procs = []
        for i in range(1, count + 1):
            cmd = self.configure_cmd(args, build=f"b{i}")
            procs.append(
                subprocess.Popen(
                    cmd,
                    cwd=str(self.dir / "cwd"),
                    env=self.environment(rounds_env),
                    stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT,
                    **NEW_SESSION,
                )
            )
        results = []
        for proc in procs:
            stdout, _ = proc.communicate(timeout=600)
            results.append((proc.returncode, stdout.decode("utf-8", "replace").replace("\r\n", "\n")))
        return results

    def script(self, *args, file=None):
        """Runs a cmake -P script (the probe script by default); sets rc and out."""
        cmd = [str(self.cfg.cmake), self.gate(), f"-DOCX_CMAKE={self.module}", *args, "-P", file or self.script_file]
        self.rc, self.out = self._run(cmd)
        self._warnings()
        return self

    def _warnings(self):
        # The gate does nothing under -P below 4.4, so a warning in the output stands in for it
        # (CMK-TEST-02). Two warnings are part of the scenarios: the module's own "checked by TLS
        # alone" and CMake's note on a -D the path under test never read.
        for chunk in re.split(r"(?=CMake (?:Deprecation )?Warning)", self.out)[1:]:
            flat = re.sub(r"\s+", " ", chunk)
            if "checked by TLS alone" in flat or "Manually-specified variables were not used" in flat:
                continue
            if any(text in flat for text in self.allowed_warnings):
                continue
            self.check(f"unexpected CMake warning: {flat[:200]}")

    @property
    def flat(self):
        text = re.sub(r"\s+", " ", self.out)
        # Project cases name paths with '/'; CMake and ocx print a Windows path with '\\'.
        return text.replace("\\", "/") if (WINDOWS and self.norm_slashes) else text

    # --- assertions: collected, reported together ---
    def check(self, message):
        self.failed.append(message)

    def expect(self, condition, message):
        if not condition:
            self.check(message)

    def assert_ok(self):
        self.expect(self.rc == 0, f"expected exit 0, got {self.rc}")

    def assert_fail(self):
        self.expect(self.rc != 0, "expected non-zero exit")

    def assert_out(self, text):
        self.expect(text in self.flat, f"output lacks: {text}")

    def assert_match(self, regex):
        self.expect(re.search(regex, self.flat) is not None, f"output lacks a match for: {regex}")

    def assert_no_out(self, text):
        self.expect(text not in self.flat, f"output has: {text}")

    def assert_refused(self, text):
        """A negative test: non-zero exit, a CMake Error header, the find_ocx text and the reason, together."""
        self.assert_fail()
        self.expect(re.search(r"CMake (Deprecation )?Error", self.out) is not None, "no 'CMake Error' header in the output")
        self.assert_out("find_ocx:")
        self.assert_out(text)

    def assert_result(self, exe, source):
        self.assert_ok()
        self.assert_out(f"RESULT exe={exe}")
        self.assert_out(f"source={source}")

    def assert_reqs(self, pattern, count):
        got = self.fx.requests(pattern)
        self.expect(got == count, f"expected {count} request(s) matching '{pattern}', got {got}")

    def assert_no_reqs(self):
        first = self.fx.any_request()
        self.expect(first is None, f"the server saw a request: {first}")

    def no_entry(self):
        """After a refusal the cache root holds no install, only the staging directory and the locks."""
        root = Path(self.root)
        self.expect(not (root / self.canary_full).exists(), "a cache entry exists")
        left = [p.name for p in root.iterdir()] if root.exists() else []
        left = [n for n in left if n not in (".staging", ".lock", ".ensure.lock")]
        self.expect(not left, f"the cache root holds: {left}")

    def no_staged_files(self):
        staging = Path(self.root) / ".staging"
        files = [p for p in staging.rglob("*") if p.is_file()] if staging.exists() else []
        self.expect(not files, "files left in staging")

    def staging_empty(self):
        staging = Path(self.root) / ".staging"
        self.expect(not (staging.exists() and any(staging.iterdir())), "staging not empty")

    def source_json(self):
        return Path(self.entry(), "source.json").read_text(encoding="utf-8")

    # --- download fixture ---
    def serve(self):
        self.fx = Fixture(self)
        return self.fx

    def dl(self, manifest):
        """Arguments that point a configure at a fixture manifest, with the fixture CA."""
        return [f"-DOCX_INSTALL_CA_BUNDLE={self.fx.ca}", f"-DOCX_INSTALL_DIST_URL={self.fx.mf(manifest)}"]

    def tree_contains(self, directory, needle):
        data = needle.encode()
        for path in Path(directory).rglob("*"):
            if path.is_file() and data in path.read_bytes():
                return True
        return False


    # --- project cases: a fixture project, a source tree, configure, build, ctest ---
    def fixture(self, name):
        """Copies tests/fixtures/projects/<name> (ocx.toml and the lock the canary made) to <dir>/proj."""
        shutil.rmtree(self.dir / "proj", ignore_errors=True)
        shutil.copytree(HERE / "fixtures" / "projects" / name, self.dir / "proj", ignore=IGNORE_STRAY)

    def fixture_path(self, name, leaf):
        return HERE / "fixtures" / "projects" / name / leaf

    def mk(self, body):
        """Writes <dir>/src/CMakeLists.txt: the module is included, `show(<name>)` prints <name>_EXEC, then `body`."""
        header = (
            "cmake_minimum_required(VERSION 3.25)\n"
            "project(t LANGUAGES NONE)\n"
            f'include("{self.module}")\n'
            f'set(PY "{self.python}")\n'
            f'set(SHOWENV "{posix(HERE / "projects" / "showenv.py")}")\n'
            f'set(RUNCAP "{posix(HERE / "projects" / "runcap.py")}")\n'
            "function(show n)\n"
            '  message(STATUS "CMD|${CMAKE_COMMAND}")\n'
            "  foreach(e IN LISTS ${n}_EXEC)\n"
            '    message(STATUS "E:${n}|${e}")\n'
            "  endforeach()\n"
            "endfunction()\n"
        )
        self.write("src/CMakeLists.txt", header + body)

    def plain(self, body):
        """An unedited CMakeLists.txt: it never includes the module."""
        self.write("src/CMakeLists.txt", body)

    def preamble(self, body):
        """The top-level include a consumer lists in CMAKE_PROJECT_TOP_LEVEL_INCLUDES."""
        self.write("src/ocx_preamble.cmake", f'include("{self.module}")\n' + body)

    def project_files(self, name):
        """Project file and lock of a fixture into the source directory: the default FILE of the surfaces."""
        (self.dir / "src").mkdir(exist_ok=True)
        for leaf in ("ocx.toml", "ocx.lock"):
            shutil.copy2(HERE / "fixtures" / "projects" / name / leaf, self.dir / "src" / leaf)

    def top_level(self):
        return f"-DCMAKE_PROJECT_TOP_LEVEL_INCLUDES={self.src}/ocx_preamble.cmake"

    def links(self):
        return f"{self.src}/.ocx/toolchain/links"

    def conf(self, *args, keep=False, generator="Ninja", build="build", src=None):
        """Configures <dir>/src with the canary as OCX_EXECUTABLE; sets rc and out. `keep` reuses the build tree."""
        self.norm_slashes = True
        if not keep:
            shutil.rmtree(self.dir / build, ignore_errors=True)
        cmd = [str(self.cfg.cmake), self.gate(), "--log-level=VERBOSE", "-G", generator]
        if generator == "Ninja":
            cmd.append(f"-DCMAKE_MAKE_PROGRAM={self.cfg.ninja}")
        cmd += ["-S", src or self.src, "-B", self.p(build), f"-DOCX_EXECUTABLE={self.ocx}", f"-DPROJ={self.prj}", *args]
        self.rc, self.out = self._run(cmd)
        self._warnings()
        return self

    def run_split(self, cmd, cwd=None, extra_env=None, timeout=900):
        """(rc, stdout, stderr) of a command in the test environment."""
        result = subprocess.run(cmd, cwd=str(cwd or self.dir / "cwd"), env=self.environment(extra_env), capture_output=True, timeout=timeout, **NEW_SESSION)
        text = lambda data: data.decode("utf-8", "replace").replace("\r\n", "\n")
        return result.returncode, text(result.stdout), text(result.stderr)

    def build(self, *args, build="build", extra_env=None):
        """cmake --build; sets brc, bout, berr, and rc and out to the two together."""
        self.brc, self.bout, self.berr = self.run_split([str(self.cfg.cmake), "--build", self.p(build), *args], extra_env=extra_env)
        self.rc, self.out = self.brc, self.bout + self.berr
        return self

    def ctest(self, build="build"):
        ctest = Path(self.cfg.cmake).with_name("ctest" + (".exe" if WINDOWS else ""))
        self.rc, self.out = self._run([str(ctest), "--output-on-failure", "-V"], cwd=self.dir / build)
        return self

    def run_script(self, script, *args):
        """cmake -P <script> with the canary as OCX_EXECUTABLE and PROJ set."""
        self.norm_slashes = True
        cmd = [str(self.cfg.cmake), f"-DPROJ={self.prj}", f"-DOCX_EXECUTABLE={self.ocx}", *args, "-P", str(script)]
        self.rc, self.out = self._run(cmd)
        return self

    def assert_build_ok(self):
        self.expect(self.brc == 0, f"build failed with {self.brc}: {self.berr[-400:]}")

    def count(self, text, haystack=None):
        text_flat = re.sub(r"\s+", " ", self.out if haystack is None else haystack)
        return text_flat.count(text)

    def assert_count(self, text, want, haystack=None):
        got = self.count(text, haystack)
        self.expect(got == want, f"expected {want} occurrence(s) of '{text}', got {got}")

    def assert_in(self, haystack, text):
        self.expect(text in re.sub(r"\s+", " ", haystack), f"output lacks: {text}")

    def assert_not_in(self, haystack, text):
        self.expect(text not in re.sub(r"\s+", " ", haystack), f"output has: {text}")

    def assert_elems(self, name, want):
        """<name>_EXEC, printed by show(), has exactly these elements in this order."""
        got = re.findall(rf"(?m)^-- E:{re.escape(name)}\|(.*)$", self.out)
        if got != list(want):
            self.check("prefix %s differs.\n      got:\n%s\n      want:\n%s" % (name, "\n".join("        " + g for g in got), "\n".join("        " + w for w in want)))

    def cmd_of(self):
        match = re.search(r"(?m)^-- CMD\|(.*)$", self.out)
        return match.group(1) if match else ""

    def head_elems(self, ocx=None, package=False):
        """The default head of every prefix, up to and including the ocx path."""
        ocx = ocx or self.ocx
        elems = [self.cmd_of(), "-E", "env", f"OCX_BINARY_PIN={ocx}"]
        if not package:  # ocx_package sets no OCX_NO_PROJECT
            elems.append("OCX_NO_PROJECT=1")
        elems += ["OCX_NO_CONSENT=1", "OCX_NO_UPDATE_CHECK=1", "OCX_SELF_UPDATE=manual", "OCX_NO_CONFIG_REFRESH=1"]
        elems += ["--unset=OCX_NO_VERIFY", "--unset=OCX_ALLOW_YANKED", "--", ocx]
        return elems

    def tree_listing(self, directory):
        """Path, size and mtime of everything below a directory."""
        out = []
        for path in sorted(Path(directory).rglob("*")):
            info = path.lstat()
            out.append((str(path), info.st_size, info.st_mtime_ns))
        return out

    def packages_in(self, home):
        packages = Path(home) / "packages"
        return sum(1 for path in packages.rglob("*") if path.is_file()) if packages.exists() else 0

    def pkg_id(self, fixture, binding):
        """`<declared>@<digest>` of a binding of a fixture lock for this host: a package id that names one build."""
        lock = tomllib.loads((HERE / "fixtures" / "projects" / fixture / "ocx.lock").read_text(encoding="utf-8"))
        arch = "arm64" if platform.machine().lower() in ("arm64", "aarch64") else "amd64"
        os_name = "windows" if WINDOWS else "darwin" if MACOS else "linux"
        for tool in lock["tool"]:
            if tool["name"] == binding:
                keys = [key for key in tool["platforms"] if key.split("+")[0] == f"{os_name}/{arch}"]
                key = next((k for k in keys if "glibc" in k), keys[0])
                return f"{tool['declared']}@{tool['platforms'][key]}"
        raise KeyError(binding)

    def digest_of(self, fixture, binding):
        return self.pkg_id(fixture, binding).split("@", 1)[1]

    # --- a stand-in for ocx that logs, intercepts and forwards to the canary ---
    def wrap(self, *, log=False, envlog=False, on=(), name="ocxw"):
        """Makes <dir>/<name> and points self.ocx at it. `log`: argv per call to <dir>/ocx.log; `envlog`: also the
        OCX_ variables (CALL and ENV lines). `on`: (glob over the joined arguments, answer) pairs, answered instead
        of the canary; every other call goes to the canary with the same arguments and streams."""
        (self.dir / "ocx.log").write_text("", encoding="utf-8")
        path = self.stand_in(name, log=posix(self.dir / "ocx.log") if log or envlog else None, envlog=envlog, forward=self.canary, rules=on)
        self.ocx = path
        return path

    def answer(self, stdout="", stderr="", code=0, *, out_file=None, sleep=0):
        """What a stand-in rule does: print the text (or copy `out_file`, read at call time) to stdout, the
        stderr text to stderr, wait `sleep` seconds first, exit with `code`."""
        self.answers += 1
        out = out_file or self.write(f"answer{self.answers}.out", stdout)
        err = self.write(f"answer{self.answers}.err", stderr + ("\n" if stderr else ""))
        return (out, err, code, sleep)

    def log_lines(self):
        path = self.dir / "ocx.log"
        return path.read_text(encoding="utf-8").splitlines() if path.exists() else []

    def log_count(self, pattern):
        """Lines of the wrapper log that match a regex (grep -E semantics)."""
        return sum(1 for line in self.log_lines() if re.search(pattern, line))

    def env_of(self, pattern):
        """The ENV line of the first logged call whose CALL line matches."""
        lines = self.log_lines()
        for i, line in enumerate(lines):
            if line.startswith("CALL: ") and re.search(pattern, line) and i + 1 < len(lines):
                return lines[i + 1][len("ENV: "):]
        return ""

    def child_env(self):
        """The OCX_* lines the showenv child printed in the build output."""
        return sorted(line for line in self.bout.splitlines() if line.startswith("OCX_"))


# --- the warm package store: one per test run, shared read-mostly by the cases that need it ---

# fixture project -> the groups whose packages the store must hold
WARM_PROJECTS = (("basic", ("default", "extra")), ("pipx", ("default",)), ("surf", ("toolchain", "deps")))


def scratch_env(work, store):
    """A scrubbed environment whose home and OCX_HOME are scratch: the user's own store gains nothing."""
    env = {
        "PATH": os.pathsep.join(system_path()),
        "HOME": str(work / "home"),
        "OCX_HOME": str(store),
        "OCX_NO_CONSENT": "1",
        "OCX_NO_UPDATE_CHECK": "1",
        "OCX_SELF_UPDATE": "manual",
        "OCX_NO_CONFIG_REFRESH": "1",
        "ZIG_GLOBAL_CACHE_DIR": str(work / "zigcache"),
    }
    for key in KEPT_WINDOWS:
        if key in os.environ:
            env[key] = os.environ[key]
    if WINDOWS:
        env["USERPROFILE"] = env["HOME"]
        env["LOCALAPPDATA"] = str(work / "home" / "AppData" / "Local")
    Path(env["HOME"]).mkdir(parents=True, exist_ok=True)
    Path(store).mkdir(parents=True, exist_ok=True)
    return env


def build_warm_store(canary, store, workroot):
    """Fills <store> with the packages of the fixture projects through `ocx pull`; returns an error text or ''.
    Runs in a scratch directory and a scrubbed environment, so the user's own store gains nothing."""
    work = Path(workroot).resolve() / "warm-work"
    shutil.rmtree(work, ignore_errors=True)
    work.mkdir(parents=True)
    env = scratch_env(work, store)
    for name, groups in WARM_PROJECTS:
        shutil.copytree(HERE / "fixtures" / "projects" / name, work / name, ignore=IGNORE_STRAY)
        cmd = [canary, "--project", str(work / name), "pull"]
        for group in groups:
            cmd += ["-g", group]
        started = time.time()
        result = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=1200, **NEW_SESSION)
        print(f"warm store: {name} {' '.join(groups)} in {time.time() - started:.0f} s (exit {result.returncode})", flush=True)
        if result.returncode != 0:
            return f"ocx pull of the fixture {name} failed ({result.returncode}):\n{result.stdout}\n{result.stderr}"
    shutil.rmtree(work, ignore_errors=True)
    return ""


def build_fake(canary, store, workroot, out):
    """Compiles tests/ocxfake.c to <out>; returns an error text or ''. macOS uses the system cc (zig 0.15.2 cannot
    link there); every other system uses the zig of the warm store, through `ocx exec` in a scratch directory."""
    out = Path(out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    source = str(HERE / "ocxfake.c")
    work = Path(workroot).resolve() / "fake-work"
    shutil.rmtree(work, ignore_errors=True)
    work.mkdir(parents=True)
    env = scratch_env(work, store)
    if MACOS:
        cmd = ["cc", "-O1", "-o", str(out), source]
    else:
        shutil.copytree(HERE / "fixtures" / "projects" / "surf", work / "surf", ignore=IGNORE_STRAY)
        cmd = [canary, "--project", str(work / "surf" / "ocx.toml"), "exec", "-g", "toolchain", "--", "zig", "cc", "-O1", "-o", str(out), source]
        if WINDOWS:
            cmd.append("-lshell32")
    result = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=600, **NEW_SESSION)
    if result.returncode != 0 or not out.is_file():
        return f"compiling the ocx stand-in failed ({result.returncode}): {' '.join(cmd)}\n{result.stdout}\n{result.stderr}"
    shutil.rmtree(work, ignore_errors=True)
    return ""


def run_case(entry, cfg):
    """Runs one registered case; returns (status, text) with status pass, skip or fail."""
    platform_skip = entry["skip"].get(OS_NAME)
    if platform_skip:
        return "skip", platform_skip
    t = T(cfg, entry["name"], entry["needs"])
    if "warm" in entry["needs"].split("+"):
        warm = Path(cfg.warm) if cfg.warm else None
        if warm is None or not any((warm / "packages").glob("*")):
            return "fail", f"the warm store is missing or empty ({cfg.warm}); run the warm_store/setup fixture first"
        t.ocx_home = cfg.warm
    status, text = "pass", ""
    try:
        if entry["server"]:
            t.serve()
        entry["fn"](t)
        if t.failed:
            status = "fail"
            text = "\n".join(f"  {m}" for m in t.failed)
    except Skip as reason:
        status, text = "skip", str(reason)
    except Exception as error:  # a crash in the case is a failure, never a pass
        status = "fail"
        import traceback

        text = "".join(traceback.format_exception(error))
    finally:
        if t.fx:
            t.fx.close()
    if status == "fail":
        text += f"\n  --- last output (rc={t.rc}), directory {t.dir}:\n" + "\n".join(f"  | {line}" for line in t.out.splitlines()[:60])
    elif not cfg.keep:
        shutil.rmtree(t.dir, ignore_errors=True)
    return status, text


# stat is imported for cases that read file modes.
__all__ = ["build_warm_store", "build_fake", "case", "T", "Skip", "Config", "run_case", "CASES", "EXE", "WINDOWS", "MACOS", "LINUX", "OS_NAME", "stat", "posix", "host_target", "other_target", "sha256_file", "sha256_bytes", "REPO", "HERE"]
