# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""Runs a command and keeps what it printed apart: runcap.py <out> <err> -- <command>...

Writes the stdout of the command to <out>, its stderr to <err> and its exit code to <out>.rc, echoes
both streams and exits with the code of the command: a build target can then be checked for
what the tool printed and for the exit code the exec form forwarded, whatever the generator shows.
"""

import subprocess
import sys

out, err = sys.argv[1], sys.argv[2]
assert sys.argv[3] == "--", "usage: runcap.py <out> <err> -- <command>..."
result = subprocess.run(sys.argv[4:], capture_output=True)
for path, data in ((out, result.stdout), (err, result.stderr)):
    with open(path, "wb") as handle:
        handle.write(data)
with open(out + ".rc", "w", encoding="ascii") as handle:
    handle.write(str(result.returncode))
sys.stdout.buffer.write(result.stdout)
sys.stderr.buffer.write(result.stderr)
sys.exit(result.returncode)
