# Cast scripts

Each `*.sh` here is one docs terminal cast. Pages embed a cast with `<!-- cast: <key> -->`; `site/scripts/record-casts.mjs` records it at build.

- The `cast` region is what the page shows and the recording types. `setup` and the verification
  after it run silently.
- Project files live in `fixtures/<script>/` and are copied into the empty work directory, so pages
  can show them with `<!-- snippet: site/casts/fixtures/<script>/CMakeLists.txt -->`.
- Headers (`# cast`, `# doc`, `# title`, `# description`, optional `# dir`, optional `# only: <host system>`) come first, then a blank line.
- `# cast: true` scripts are tested (`doc/<key>` in ctest, `tests/casts.cmake`) and recorded. `# cast: at-release`
  scripts (with `# release_doc:` in place of `# doc:`) need the default ocx download, which refuses until 0.7.0 is
  in the embedded snapshot; the recorder and ctest skip them and no page cites them. At release: flip the header
  to `true`, rename `release_doc` to `doc`, and let the page embed the cast.

Run one script: `ocx exec -- site/scripts/run-cast-script.sh site/casts/<script>.sh`.
The wrapper gives the script an empty cwd, a fresh `HOME` and `OCX_HOME`, `FIND_OCX_ROOT` and a
`PATH` with cmake and ninja but never ocx (a script adds the directory of `$CAST_OCX` to its own
`PATH` where the case needs ocx found). `CAST_OCX` is the ocx the module runs through: `task site:casts` and
ctest set it to the repository's 0.7.0 canary (`task test:binary BINDING=ocx`); unset, it is the first `ocx` on `PATH`.
Environment knobs:

- `CAST_TMP=<dir>`: use and keep this directory instead of a throwaway one.
- `CAST_OCX_HOME=<dir>`: reuse a warm `OCX_HOME` for faster ctest runs; a recording always starts cold.
- `CAST_OCX_EXECUTABLE=<path>`: run the module through this ocx (becomes `OCX_EXECUTABLE`).

Record all casts with `task site:casts`; it needs asciinema (`ocx.toml`), cmake, ninja and network.
- `# only: Linux` disables the ctest on any other host (it shows as Not Run). The recorder runs on Linux.
