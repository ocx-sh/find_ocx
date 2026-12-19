#!/usr/bin/env bash
# cast: at-release
# release_doc: guides-download-ocx/mirror
# title: Download ocx through an https mirror
# description: Ask for the download with OCX_INSTALL_MIRROR_URL pointing at an internal https host that serves the release archives.

# Recorded at release: the mirror must speak https, and the default download needs ocx 0.7.0 in the embedded snapshot.
# The recorder and the ctest registration skip every script whose header is not "# cast: true".
set -euo pipefail

# region setup
mkdir cmake
cp "$FIND_OCX_ROOT/Findocx.cmake" "$FIND_OCX_ROOT/ocx.cmake" cmake/
cp "$FIND_OCX_ROOT/examples/tutorial"/{CMakeLists.txt,ocx.toml} .
# endregion setup

# region cast
cmake -S . -B build -DOCX_BOOTSTRAP=ON -DOCX_INSTALL_MIRROR_URL=https://mirror.example/ocx
# endregion cast
