# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

"""Test child of the project cases: prints every OCX_ variable it was started with, then the named ones, as NAME=value."""

import os
import sys

for name in sorted(os.environ):
    if name.startswith("OCX_") or name in sys.argv[1:]:
        print(f"{name}={os.environ[name]}")
