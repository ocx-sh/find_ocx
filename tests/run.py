# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""CTest entry of the module tests.

  run.py list              one line per case: <name>|<once or per-cmake>|<skip reason on this OS>|<needs: warm, cold, fake or none, joined with +>
  run.py warm ...          fills the warm package store the cases of `needs warm` read (the CTest fixture setup)
  run.py fake ...          compiles tests/ocxfake.c, the stand-in for ocx (the CTest fixture setup of the cases of `needs fake`)
  run.py run <case> ...    runs one case; exit 0 pass, 1 fail, 77 skipped (ctest SKIP_RETURN_CODE)

Standard library only. Run it with `python -I`: it adds its own directory to sys.path.
"""

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import cases_discovery  # noqa: E402,F401
import cases_download  # noqa: E402,F401
import cases_extra  # noqa: E402,F401
import cases_findocx  # noqa: E402,F401
import cases_selfupdate  # noqa: E402,F401
import cases_surfaces  # noqa: E402,F401
import cases_tools  # noqa: E402,F401
import harness  # noqa: E402

SKIP_CODE = 77


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("list")
    warm = sub.add_parser("warm")
    warm.add_argument("--canary", required=True)
    warm.add_argument("--store", required=True)
    warm.add_argument("--workdir", required=True)
    fake = sub.add_parser("fake")
    fake.add_argument("--canary", required=True)
    fake.add_argument("--store", required=True)
    fake.add_argument("--workdir", required=True)
    fake.add_argument("--out", required=True)
    run = sub.add_parser("run")
    run.add_argument("name")
    run.add_argument("--cmake", required=True)
    run.add_argument("--cmake-version", default="")
    run.add_argument("--canary", required=True)
    run.add_argument("--previous", required=True)
    run.add_argument("--ninja", required=True)
    run.add_argument("--workdir", required=True)
    run.add_argument("--label", required=True)
    run.add_argument("--warm")
    run.add_argument("--fake")
    args = parser.parse_args()

    if args.command == "list":
        for entry in harness.CASES:
            reason = entry["skip"].get(harness.OS_NAME, "")
            print(f"{entry['name']}|{'once' if entry['once'] else 'per-cmake'}|{reason}|{entry['needs'] or 'none'}")
        return 0

    if args.command == "warm":
        problem = harness.build_warm_store(args.canary, args.store, args.workdir)
        if problem:
            print(problem)
            return 1
        return 0

    if args.command == "fake":
        problem = harness.build_fake(args.canary, args.store, args.workdir, args.out)
        if problem:
            print(problem)
            return 1
        return 0

    matches = [entry for entry in harness.CASES if entry["name"] == args.name]
    if len(matches) != 1:
        print(f"run.py: no single case named {args.name!r}", file=sys.stderr)
        return 2
    status, text = harness.run_case(matches[0], harness.Config(args))
    if status == "skip":
        print(f"SKIP: {text}")
        return SKIP_CODE
    if status == "fail":
        print(f"FAIL {args.name} [{args.label}]\n{text}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
