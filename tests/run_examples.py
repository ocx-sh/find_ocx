# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""Configures, builds and tests every project under examples/ on each CMake binary (`task test:examples`).

An example is staged into a scratch directory with ocx.cmake and Findocx.cmake in its cmake/ directory, which is
where a consumer vendors them. Every ocx process of the run gets one scratch OCX_HOME and a scratch HOME, and the
canary reaches the module through OCX_EXECUTABLE. The packages are pulled once and reused by every later example
and CMake binary of the run. Exit 0 when every example passes on every binary, 1 otherwise.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
WINDOWS = sys.platform == "win32"
MACOS = sys.platform == "darwin"
CONFIG = "Release"
STEP_TIMEOUT = 1800  # an example pulls packages on the first run (a compiler, a Python)
KEPT_WINDOWS = ("SYSTEMROOT", "SYSTEMDRIVE", "WINDIR", "COMSPEC", "PATHEXT", "PROCESSOR_ARCHITECTURE", "NUMBER_OF_PROCESSORS", "PROGRAMDATA", "PROGRAMFILES", "PROGRAMFILES(X86)", "COMMONPROGRAMFILES")
DEAD_PROXY = "http://127.0.0.1:9"


class Fail(Exception):
    pass


class Skip(Exception):
    pass


class Example:
    """One directory of examples/ and what its run must show."""

    def __init__(self, name, steps=None, **kw):
        self.name = name
        self.steps = steps or standard
        self.kw = kw


class Ctx:
    """The scratch state of one example on one CMake binary."""

    def __init__(self, args, cmake, label, ex):
        self.args, self.cmake, self.label, self.ex = args, Path(cmake), label, ex
        self.root = Path(args.workdir).resolve() / label / ex.name
        self.src = self.root / "src"
        self.log = []
        major, minor = (int(p) for p in label.split(".")[:2])
        self.gate = "-Werror=author" if (major, minor) >= (4, 4) else "-Werror=dev"
        self.ctest = self.cmake.with_name("ctest.exe" if WINDOWS else "ctest")

    def stage(self):
        shutil.rmtree(self.root, ignore_errors=True)
        shutil.copytree(REPO / "examples" / self.ex.name, self.src)
        (self.src / "cmake").mkdir(exist_ok=True)
        for name in ("ocx.cmake", "Findocx.cmake"):
            shutil.copy2(REPO / name, self.src / "cmake" / name)

    def env(self, extra=None):
        work = Path(self.args.workdir).resolve()
        home = work / "home"
        base = {
            "PATH": os.pathsep.join([str(Path(self.args.ninja).parent), *system_path()]),
            "HOME": str(home),
            "OCX_HOME": str(work / "ocx-home"),
            "OCX_EXECUTABLE": str(Path(self.args.canary).resolve()),
            "OCX_NO_CONSENT": "1",
            "OCX_NO_UPDATE_CHECK": "1",
            "OCX_SELF_UPDATE": "manual",
            "OCX_NO_CONFIG_REFRESH": "1",
            "ZIG_GLOBAL_CACHE_DIR": str(work / "zig-cache"),
            "TMPDIR": str(work / "tmp"),
            "PYTHONUTF8": "1",
        }
        if WINDOWS:
            for key in KEPT_WINDOWS:
                for name in (key, key.title()):
                    if name in os.environ:
                        base[key] = os.environ[name]
                        break
            base["USERPROFILE"] = str(home)
            base["LOCALAPPDATA"] = str(home / "AppData" / "Local")
            base["APPDATA"] = str(home / "AppData" / "Roaming")
            base["TEMP"] = base["TMP"] = base["TMPDIR"]
        base.update(extra or {})
        return base

    def run(self, step, cmd, cwd=None, extra_env=None, want=0, expect=(), forbid=()):
        """Runs a command; fails unless its exit status is `want` and every regex of `expect` (none of `forbid`) matches."""
        proc = subprocess.run([str(c) for c in cmd], cwd=str(cwd or self.src), env=self.env(extra_env), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace", timeout=STEP_TIMEOUT)
        out = proc.stdout.replace("\\", "/") if WINDOWS else proc.stdout
        self.log.append(f"--- {step}: {' '.join(str(c) for c in cmd)} (exit {proc.returncode})")
        if proc.returncode != want:
            raise Fail(f"{step}: exit {proc.returncode}, wanted {want}\n{tail(proc.stdout)}")
        for pattern in expect:
            if not re.search(pattern, out, re.M):
                raise Fail(f"{step}: output lacks /{pattern}/\n{tail(proc.stdout)}")
        for pattern in forbid:
            if re.search(pattern, out, re.M):
                raise Fail(f"{step}: output has /{pattern}/\n{tail(proc.stdout)}")
        return out

    def configure(self, *extra, preset=None, build="build", expect=(), forbid=(), extra_env=None, want=0):
        cmd = [self.cmake, self.gate, f"-DCMAKE_BUILD_TYPE={CONFIG}", *extra]
        if preset:
            cmd += ["--preset", preset]
        else:
            cmd += ["-S", ".", "-B", build, "-G", "Ninja"]
        return self.run(f"configure {preset or build}", cmd, expect=expect, forbid=forbid, extra_env=extra_env, want=want)

    def build(self, build="build", *targets, expect=(), extra_env=None):
        cmd = [self.cmake, "--build", build, "--config", CONFIG]
        for target in targets:
            cmd += ["--target", target]
        return self.run(f"build {build} {' '.join(targets)}".strip(), cmd, expect=expect, extra_env=extra_env)

    def test(self, build="build", extra_env=None):
        cmd = [self.ctest, "--test-dir", build, "-C", CONFIG, "--output-on-failure", "--no-tests=error", "--timeout", "900"]
        return self.run(f"ctest {build}", cmd, extra_env=extra_env)


def system_path():
    if WINDOWS:
        root = os.environ.get("SystemRoot", r"C:\Windows")
        return [os.path.join(root, "System32"), root]
    return ["/usr/bin", "/bin"]


def tail(text, lines=40):
    return "\n".join("    | " + line for line in text.splitlines()[-lines:])


# --- the flows ---------------------------------------------------------------------------------------------


def standard(ctx, configure=(), configure_args=(), build=(), extra_targets=(), test=True):
    """Configure, build, test. `configure`/`build`: regexes the output must match."""
    ctx.configure(*configure_args, expect=configure)
    ctx.build("build", expect=build)
    for target in extra_targets:
        ctx.build("build", target)
    if test:
        ctx.test()


def cross_build(ctx):
    # The ocx 0.7 canary fails to extract this linux/arm64 package off Linux: archive_entry_escape on share/terminfo/2/2621a (CI run 50518039063, macOS and Windows).
    if MACOS or WINDOWS:
        raise Skip("the canary cannot extract the linux/arm64 package here (archive_entry_escape)")
    ctx.configure("-DCMAKE_TOOLCHAIN_FILE=toolchain.cmake", expect=[r"example: target library at .*python3\.14"])
    ctx.build()
    ctx.test()


def policy(ctx):
    # The ambient value must not reach the strict prefix; the call puts it in the relaxed one.
    ctx.configure(expect=[r"example: relaxed prefix has OCX_NO_VERIFY=1", r"example: strict prefix has none"], extra_env={"OCX_NO_VERIFY": "1", "OCX_ALLOW_YANKED": "1"})
    ctx.build()
    ctx.test()


def offline(ctx):
    """An online build warms the store; a fresh build tree then configures, builds and tests with the network dead."""
    ctx.configure(preset="online")
    ctx.build("build/online")
    dead = {"HTTP_PROXY": DEAD_PROXY, "HTTPS_PROXY": DEAD_PROXY, "ALL_PROXY": DEAD_PROXY, "http_proxy": DEAD_PROXY, "https_proxy": DEAD_PROXY, "all_proxy": DEAD_PROXY, "NO_PROXY": ""}
    ctx.configure(preset="offline", extra_env=dead)
    ctx.build("build/offline", extra_env=dead)
    ctx.test("build/offline", extra_env=dead)


def toolchain(ctx):
    """The unedited CMakeLists.txt resolves jq and Python3 through the include file of each preset."""
    where = r"(\.ocx/toolchain/|/packages/)"
    ctx.configure(preset="default", expect=[rf"example: jq at .*{where}", rf"example: Python3 at .*{where}"], forbid=[r"example: Greeting served"])
    ctx.build("build/default")
    ctx.test("build/default")
    ctx.configure(preset="chained", expect=[rf"example: jq at .*{where}", rf"example: Python3 at .*{where}", r"example: Greeting served by the project provider"])
    ctx.build("build/chained")
    ctx.test("build/chained")


def toolchain_compiler(ctx):
    """zig named in the include file: the second `cmake --preset` needs no --fresh."""
    # zig 0.15.2 cannot link against the macOS 26 SDK: CMake's own compiler check builds a static library there.
    static = ["-DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY"] if MACOS else []
    ctx.configure(*static, preset="compiler", expect=[r"example: C compiler .*zig"])
    ctx.configure(*static, preset="compiler", expect=[r"example: C compiler .*zig"])
    if MACOS:
        raise Skip("configured twice; the build is skipped because zig 0.15.2 cannot link against the macOS 26 SDK")
    ctx.build("build/compiler")
    ctx.test("build/compiler")


EXAMPLES = [
    Example("tutorial", lambda c: standard(c, build=[r"jq-\d"], test=False)),
    Example("project", lambda c: standard(c, extra_targets=["lint"])),
    Example("targets", standard),
    Example("package", lambda c: standard(c, configure=[r"example: find_program found .*jq"], build=[r"\"greeting\""])),
    Example("find_package", lambda c: standard(c, configure=[r"example: ocx \d+\.\d+\.\d+ at .*\(explicit\)"], test=True)),
    Example("cross_build", cross_build),
    Example("policy", policy),
    Example("offline", offline),
    Example("toolchain", toolchain),
    Example("toolchain_compiler", toolchain_compiler),
]


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--canary", required=True, help="absolute path of the ocx binary the module is tested against")
    parser.add_argument("--cmake", action="append", required=True, metavar="X.Y=PATH", help="a CMake binary, labelled with its major.minor (repeatable)")
    parser.add_argument("--ninja", required=True, help="absolute path of ninja, the generator of every configure")
    parser.add_argument("--workdir", required=True, help="scratch root: stages, OCX_HOME and HOME of the run")
    parser.add_argument("--only", action="append", default=[], help="run this example only (repeatable)")
    parser.add_argument("--keep", action="store_true", help="keep the staged directories of a passing example")
    parser.add_argument("--list", action="store_true", help="print the example names and exit")
    args = parser.parse_args()
    if args.list:
        print("\n".join(ex.name for ex in EXAMPLES))
        return 0
    known = {ex.name for ex in EXAMPLES}
    on_disk = {p.name for p in (REPO / "examples").iterdir() if p.is_dir() and (p / "CMakeLists.txt").exists()}
    if on_disk != known:
        print(f"run_examples: examples/ holds {sorted(on_disk ^ known)} that this runner does not list (or the reverse)", file=sys.stderr)
        return 1
    for name in args.only:
        if name not in known:
            print(f"run_examples: no example {name!r}; known: {sorted(known)}", file=sys.stderr)
            return 1
    work = Path(args.workdir).resolve()
    for stale in ("home", "tmp"):
        shutil.rmtree(work / stale, ignore_errors=True)
    for sub in ("home", "tmp", "ocx-home"):
        (work / sub).mkdir(parents=True, exist_ok=True)
    legs = []
    for item in args.cmake:
        label, _, path = item.partition("=")
        legs.append((label, path))
    failed = 0
    skipped = 0
    for label, cmake in legs:
        for ex in EXAMPLES:
            if args.only and ex.name not in args.only:
                continue
            ctx = Ctx(args, cmake, label, ex)
            try:
                ctx.stage()
                ex.steps(ctx)
                status = "pass"
            except Skip as reason:
                skipped += 1
                status = f"pass ({reason})"
            except Fail as error:
                status = "FAIL"
                failed += 1
                print(f"[{label}] {ex.name}: FAIL\n  {error}\n  staged in {ctx.src}", flush=True)
                continue
            except subprocess.TimeoutExpired as error:
                status = "FAIL"
                failed += 1
                print(f"[{label}] {ex.name}: FAIL, timeout after {error.timeout} s: {error.cmd}", flush=True)
                continue
            print(f"[{label}] {ex.name}: {status}", flush=True)
            if not args.keep:
                shutil.rmtree(ctx.root, ignore_errors=True)
    print(f"run_examples: {failed} failure(s), {skipped} with a skipped step", flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
