<!-- SPDX-License-Identifier: Apache-2.0 -->
<!-- Copyright 2026 The OCX Authors -->

# Port of the scratch suite

Every case of the shell suite the new bootstrap was developed with (148 `t_*` functions) runs as a CTest
test of `tests/run.py`, once per CMake binary of the variable contract (3.25, 3.31, 4.4) as
`<case>/cmake-<version>`; a case that does not depend on the CMake binary runs once as `<case>/once`.
The case names are the scratch names. A case that cannot run on an operating system is still registered:
the driver exits 77, CTest reports it as skipped, and the reason is the test property `OCX_SKIP_REASON`
(label `skipped-on-this-os`). A skip is never a pass.

Summary: 148 of 148 ported; 9 skipped on Windows (all for the fake `ocx` or `chmod -x`, see below); none skipped on Linux or macOS; 20 cases added.

## Skips per platform

| Platform | Cases | Reason |
|---|---|---|
| Windows | `contract_extras_tolerated`, `contract_mismatch`, `contract_missing_entry`, `include_alone_runs_nothing`, `reason_core_needs_three_parts`, `reason_exit`, `reason_no_contract`, `reason_not_json` | A shell script cannot stand in for `ocx.exe`, and no portable fake binary exists. Only the below-0.7.0 refusal (the real previous release) and the did-not-run refusal (`reason_did_not_run`) run on Windows. The exit-status, not-JSON and contract-drift refusals, and the `string(JSON)` and line-ending handling on that path, are unverified on Windows. |
| Windows | `row2_non_executable_source` | `chmod -x` has no meaning on Windows. |

## Cases

| Scratch case | CTest name | Status | Note |
|---|---|---|---|
| `bootstrap_bad_argument` | `bootstrap_bad_argument/cmake-<version>` | ported |  |
| `bootstrap_bad_triple` | `bootstrap_bad_triple/cmake-<version>` | ported |  |
| `bootstrap_call_reaches_download` | `bootstrap_call_reaches_download/cmake-<version>` | ported |  |
| `bootstrap_empty_value` | `bootstrap_empty_value/cmake-<version>` | ported |  |
| `bootstrap_force_skips_discovery` | `bootstrap_force_skips_discovery/cmake-<version>` | ported |  |
| `bootstrap_invalid_value` | `bootstrap_invalid_value/cmake-<version>` | ported |  |
| `bootstrap_lazy_resolves` | `bootstrap_lazy_resolves/cmake-<version>` | ported |  |
| `bootstrap_nothing_no_permission` | `bootstrap_nothing_no_permission/cmake-<version>` | ported |  |
| `bootstrap_off_still_discovers` | `bootstrap_off_still_discovers/cmake-<version>` | ported |  |
| `bootstrap_off_with_call` | `bootstrap_off_with_call/cmake-<version>` | ported |  |
| `bootstrap_on_environment` | `bootstrap_on_environment/cmake-<version>` | ported |  |
| `bootstrap_on_reaches_download` | `bootstrap_on_reaches_download/cmake-<version>` | ported |  |
| `bootstrap_triple_dots` | `bootstrap_triple_dots/cmake-<version>` | ported |  |
| `bootstrap_version_mismatch` | `bootstrap_version_mismatch/cmake-<version>` | ported |  |
| `bootstrap_version_ok` | `bootstrap_version_ok/cmake-<version>` | ported |  |
| `ca_bundle_every_row` | `ca_bundle_every_row/cmake-<version>` | ported |  |
| `ca_bundle_invalid_without_download` | `ca_bundle_invalid_without_download/cmake-<version>` | ported |  |
| `cache_file_clean` | `cache_file_clean/cmake-<version>` | ported |  |
| `cache_relative` | `cache_relative/cmake-<version>` | ported |  |
| `cache_relative_xdg_ignored` | `cache_relative_xdg_ignored/cmake-<version>` | ported | Expected default cache root per OS (Linux ~/.cache, macOS ~/Library/Caches, Windows %LOCALAPPDATA%); the relative XDG_CACHE_HOME is set everywhere and ignored. |
| `cache_semicolon` | `cache_semicolon/cmake-<version>` | ported |  |
| `contract_extras_tolerated` | `contract_extras_tolerated/cmake-<version>` | ported; skipped on Windows | Skip reason: a shell script cannot stand in for ocx.exe, and no portable fake binary exists. |
| `contract_mismatch` | `contract_mismatch/cmake-<version>` | ported; skipped on Windows | Skip reason: a shell script cannot stand in for ocx.exe, and no portable fake binary exists. |
| `contract_missing_entry` | `contract_missing_entry/cmake-<version>` | ported; skipped on Windows | Skip reason: a shell script cannot stand in for ocx.exe, and no portable fake binary exists. |
| `dl_404_final` | `dl_404_final/cmake-<version>` | ported |  |
| `dl_408_retried` | `dl_408_retried/cmake-<version>` | ported |  |
| `dl_429_retried` | `dl_429_retried/cmake-<version>` | ported |  |
| `dl_500_retried` | `dl_500_retried/cmake-<version>` | ported |  |
| `dl_absolute_member` | `dl_absolute_member/cmake-<version>` | ported |  |
| `dl_bad_rows` | `dl_bad_rows/cmake-<version>` | ported |  |
| `dl_bad_segments` | `dl_bad_segments/cmake-<version>` | ported |  |
| `dl_bad_url_characters` | `dl_bad_url_characters/cmake-<version>` | ported |  |
| `dl_below_floor_custom` | `dl_below_floor_custom/cmake-<version>` | ported |  |
| `dl_below_floor_default` | `dl_below_floor_default/cmake-<version>` | ported |  |
| `dl_bootstrap_off_no_contact` | `dl_bootstrap_off_no_contact/cmake-<version>` | ported |  |
| `dl_ca_bundle_missing_file` | `dl_ca_bundle_missing_file/cmake-<version>` | ported |  |
| `dl_dotdot_member` | `dl_dotdot_member/cmake-<version>` | ported |  |
| `dl_extra_ca_certs_wins` | `dl_extra_ca_certs_wins/cmake-<version>` | ported |  |
| `dl_flaky_then_ok` | `dl_flaky_then_ok/cmake-<version>` | ported |  |
| `dl_force` | `dl_force/cmake-<version>` | ported |  |
| `dl_happy` | `dl_happy/cmake-<version>` | ported |  |
| `dl_hardlink_member` | `dl_hardlink_member/cmake-<version>` | ported | The "outside file was chmodded" mode check runs on POSIX only; the refusal is checked everywhere. |
| `dl_hashed_manifest` | `dl_hashed_manifest/cmake-<version>` | ported |  |
| `dl_hashed_manifest_changed` | `dl_hashed_manifest_changed/cmake-<version>` | ported |  |
| `dl_http_manifest` | `dl_http_manifest/cmake-<version>` | ported |  |
| `dl_http_mirror` | `dl_http_mirror/cmake-<version>` | ported |  |
| `dl_http_row_url` | `dl_http_row_url/cmake-<version>` | ported |  |
| `dl_latest_next_null` | `dl_latest_next_null/cmake-<version>` | ported |  |
| `dl_latest_next_pointer` | `dl_latest_next_pointer/cmake-<version>` | ported |  |
| `dl_latest_pointer` | `dl_latest_pointer/cmake-<version>` | ported |  |
| `dl_link_through_symlink` | `dl_link_through_symlink/cmake-<version>` | ported |  |
| `dl_member_names` | `dl_member_names/cmake-<version>` | ported |  |
| `dl_mirror_fragment` | `dl_mirror_fragment/cmake-<version>` | ported |  |
| `dl_mirror_no_host` | `dl_mirror_no_host/cmake-<version>` | ported |  |
| `dl_mirror_rewrite` | `dl_mirror_rewrite/cmake-<version>` | ported |  |
| `dl_missing_member` | `dl_missing_member/cmake-<version>` | ported |  |
| `dl_no_ca_bundle` | `dl_no_ca_bundle/cmake-<version>` | ported |  |
| `dl_no_permission_no_contact` | `dl_no_permission_no_contact/cmake-<version>` | ported |  |
| `dl_not_an_archive` | `dl_not_an_archive/cmake-<version>` | ported |  |
| `dl_oversized_manifest` | `dl_oversized_manifest/cmake-<version>` | ported |  |
| `dl_parallel_configures` | `dl_parallel_configures/cmake-<version>` | ported |  |
| `dl_redirect_to_http` | `dl_redirect_to_http/cmake-<version>` | ported |  |
| `dl_redirect_to_http_then_404` | `dl_redirect_to_http_then_404/cmake-<version>` | ported |  |
| `dl_refused_connection_retried` | `dl_refused_connection_retried/cmake-<version>` | ported |  |
| `dl_replaces_damaged` | `dl_replaces_damaged/cmake-<version>` | ported |  |
| `dl_schema2_manifest` | `dl_schema2_manifest/cmake-<version>` | ported |  |
| `dl_second_ensure_other_binary` | `dl_second_ensure_other_binary/cmake-<version>` | ported |  |
| `dl_short_hex_manifest_name` | `dl_short_hex_manifest_name/cmake-<version>` | ported |  |
| `dl_snapshot_contradiction` | `dl_snapshot_contradiction/cmake-<version>` | ported |  |
| `dl_stale_staging_wiped` | `dl_stale_staging_wiped/cmake-<version>` | ported |  |
| `dl_symlink_binary` | `dl_symlink_binary/cmake-<version>` | ported |  |
| `dl_tampered_archive` | `dl_tampered_archive/cmake-<version>` | ported |  |
| `dl_timeout_retried` | `dl_timeout_retried/cmake-<version>` | ported |  |
| `dl_timeout_seam_injection` | `dl_timeout_seam_injection/cmake-<version>` | ported |  |
| `dl_token_in_mirror_query` | `dl_token_in_mirror_query/cmake-<version>` | ported |  |
| `dl_traversal_latest` | `dl_traversal_latest/cmake-<version>` | ported |  |
| `dl_traversal_version` | `dl_traversal_version/cmake-<version>` | ported |  |
| `dl_two_targets` | `dl_two_targets/cmake-<version>` | ported |  |
| `dl_userinfo_manifest` | `dl_userinfo_manifest/cmake-<version>` | ported |  |
| `dl_userinfo_mirror` | `dl_userinfo_mirror/cmake-<version>` | ported |  |
| `dl_userinfo_odd_password` | `dl_userinfo_odd_password/cmake-<version>` | ported |  |
| `dl_userinfo_row_url` | `dl_userinfo_row_url/cmake-<version>` | ported |  |
| `dl_version_mismatch` | `dl_version_mismatch/cmake-<version>` | ported |  |
| `dl_wrong_version_binary` | `dl_wrong_version_binary/cmake-<version>` | ported |  |
| `dl_zip_flat` | `dl_zip_flat/cmake-<version>` | ported |  |
| `include_alone_runs_nothing` | `include_alone_runs_nothing/cmake-<version>` | ported; skipped on Windows | Skip reason: a shell script cannot stand in for ocx.exe, and no portable fake binary exists. |
| `order_executable_before_binary` | `order_executable_before_binary/cmake-<version>` | ported |  |
| `order_path_before_cache` | `order_path_before_cache/cmake-<version>` | ported |  |
| `quiet_environment` | `quiet_environment/cmake-<version>` | ported |  |
| `quiet_unset` | `quiet_unset/cmake-<version>` | ported |  |
| `reason_core_needs_three_parts` | `reason_core_needs_three_parts/cmake-<version>` | ported; skipped on Windows | Skip reason: a shell script cannot stand in for ocx.exe, and no portable fake binary exists. |
| `reason_did_not_run` | `reason_did_not_run/cmake-<version>` | ported | POSIX: a shebang to a missing interpreter. Windows: a file that is no program (ocx.exe garbage). Same refusal text. |
| `reason_exit` | `reason_exit/cmake-<version>` | ported; skipped on Windows | Skip reason: a shell script cannot stand in for ocx.exe, and no portable fake binary exists. |
| `reason_no_contract` | `reason_no_contract/cmake-<version>` | ported; skipped on Windows | Skip reason: a shell script cannot stand in for ocx.exe, and no portable fake binary exists. |
| `reason_not_json` | `reason_not_json/cmake-<version>` | ported; skipped on Windows | Skip reason: a shell script cannot stand in for ocx.exe, and no portable fake binary exists. |
| `results_in_scope` | `results_in_scope/cmake-<version>` | ported |  |
| `row1_empty_is_unset` | `row1_empty_is_unset/cmake-<version>` | ported |  |
| `row1_environment` | `row1_environment/cmake-<version>` | ported |  |
| `row1_rejects_bat` | `row1_rejects_bat/cmake-<version>` | ported | As row1_rejects_cmd. |
| `row1_rejects_cmd` | `row1_rejects_cmd/cmake-<version>` | ported | The .cmd file is a small text file, not a copy of the canary: the extension check comes first. |
| `row1_rejects_missing` | `row1_rejects_missing/cmake-<version>` | ported |  |
| `row1_rejects_previous` | `row1_rejects_previous/cmake-<version>` | ported |  |
| `row1_rejects_relative` | `row1_rejects_relative/cmake-<version>` | ported |  |
| `row1_semicolon_path` | `row1_semicolon_path/cmake-<version>` | ported |  |
| `row1_variable` | `row1_variable/cmake-<version>` | ported |  |
| `row1_variable_wins` | `row1_variable_wins/cmake-<version>` | ported |  |
| `row2_accepted_then_cached` | `row2_accepted_then_cached/cmake-<version>` | ported |  |
| `row2_bad_hex` | `row2_bad_hex/cmake-<version>` | ported |  |
| `row2_binary_without_hash` | `row2_binary_without_hash/cmake-<version>` | ported |  |
| `row2_cmd` | `row2_cmd/cmake-<version>` | ported | As row1_rejects_cmd. |
| `row2_environment` | `row2_environment/cmake-<version>` | ported |  |
| `row2_hash_without_binary` | `row2_hash_without_binary/cmake-<version>` | ported |  |
| `row2_missing_file` | `row2_missing_file/cmake-<version>` | ported |  |
| `row2_non_executable_source` | `row2_non_executable_source/cmake-<version>` | ported; skipped on Windows | Skip reason: chmod -x has no meaning on Windows. |
| `row2_outranks_pin` | `row2_outranks_pin/cmake-<version>` | ported |  |
| `row2_parallel_configures` | `row2_parallel_configures/cmake-<version>` | ported |  |
| `row2_previous_refused` | `row2_previous_refused/cmake-<version>` | ported |  |
| `row2_reinstall_idempotent` | `row2_reinstall_idempotent/cmake-<version>` | ported |  |
| `row2_relative` | `row2_relative/cmake-<version>` | ported |  |
| `row2_replaces_damaged` | `row2_replaces_damaged/cmake-<version>` | ported |  |
| `row2_wrong_hash` | `row2_wrong_hash/cmake-<version>` | ported |  |
| `row3_accepted` | `row3_accepted/cmake-<version>` | ported |  |
| `row3_beaten_by_row1` | `row3_beaten_by_row1/cmake-<version>` | ported |  |
| `row3_outranks_path` | `row3_outranks_path/cmake-<version>` | ported |  |
| `row3_rejects_cmd` | `row3_rejects_cmd/cmake-<version>` | ported | As row1_rejects_cmd. |
| `row3_rejects_previous` | `row3_rejects_previous/cmake-<version>` | ported |  |
| `row3_relative` | `row3_relative/cmake-<version>` | ported |  |
| `row4_cmd_not_found_on_path` | `row4_cmd_not_found_on_path/cmake-<version>` | ported | As row1_rejects_cmd. |
| `row4_not_cached` | `row4_not_cached/cmake-<version>` | ported |  |
| `row4_only_previous` | `row4_only_previous/cmake-<version>` | ported |  |
| `row4_relative_entries_ignored` | `row4_relative_entries_ignored/cmake-<version>` | ported |  |
| `row4_relative_entries_script_mode` | `row4_relative_entries_script_mode/cmake-<version>` | ported |  |
| `row4_skips_previous` | `row4_skips_previous/cmake-<version>` | ported |  |
| `row5_newest_first` | `row5_newest_first/cmake-<version>` | ported |  |
| `row5_no_source_json` | `row5_no_source_json/cmake-<version>` | ported |  |
| `row5_release_before_prerelease` | `row5_release_before_prerelease/cmake-<version>` | ported |  |
| `row5_tampered` | `row5_tampered/cmake-<version>` | ported |  |
| `script_mode` | `script_mode/cmake-<version>` | ported |  |
| `script_mode_refusal` | `script_mode_refusal/cmake-<version>` | ported |  |
| `second_copy_other_version` | `second_copy_other_version/cmake-<version>` | ported |  |
| `static_chmod_guarded` | `static_chmod_guarded/once` | ported | Runs once (does not depend on the CMake binary), as <case>/once. |
| `static_row2_hashes_the_copy` | `static_row2_hashes_the_copy/once` | ported | Runs once, as <case>/once. |
| `target_and_subdirectory` | `target_and_subdirectory/cmake-<version>` | ported |  |
| `version_exact_mismatch` | `version_exact_mismatch/cmake-<version>` | ported |  |
| `version_exact_ok` | `version_exact_ok/cmake-<version>` | ported |  |
| `version_invalid` | `version_invalid/cmake-<version>` | ported |  |
| `version_latest_needs_download` | `version_latest_needs_download/cmake-<version>` | ported |  |
| `version_path_mismatch` | `version_path_mismatch/cmake-<version>` | ported |  |

## Added with the rewrite

| CTest name | What it proves |
|---|---|
| `drift_contract_table_equals_the_binary/cmake-<version>` | The contract table, read from the module (`tests/projects/print_contract.cmake`), equals the bound canary's `version` output, and names exactly the entries the module needs. |
| `knob_parity_with_www_setup/once` | Every knob of the vendored `www-setup` list is classed honoured or ignored; honoured ones are read by `ocx.cmake`, ignored ones are named nowhere in it. |
| `dist_snapshot_matches_update_dist/once` | The embedded snapshot still matches the patterns of `scripts/update_dist.py` (a check of the scratch runner, not a `t_*` case). |
| `module_version_line/once` | The `__OCX_MODULE_VERSION` line keeps the shape the release tooling matches (a check of the scratch runner). |
| `find_path_from_two_directories/cmake-<version>` | `find_package(ocx 0.7 REQUIRED)` from the top directory and from a subdirectory sets every result and `ocx::ocx` both times. |
| `find_explicit_executable/cmake-<version>` | `OCX_EXECUTABLE` through the find module. |
| `find_exact_version_of_a_prerelease/cmake-<version>` | `find_package(ocx 0.7.0 EXACT)` accepts the canary (version compares by its core). |
| `find_version_too_high/cmake-<version>` | An unmet version fails REQUIRED with the exit status and the FPHSA message together. |
| `find_version_too_high_plain_leaves_no_result/cmake-<version>` | An unmet version without REQUIRED is not found, sets no result variable and creates no `ocx::ocx`, even when the variables were set before. |
| `find_not_found_clears_stale_results/cmake-<version>` | A not-found find clears result variables an earlier find left. |
| `find_not_found_required_fails/cmake-<version>` | Nothing found and no permission: REQUIRED fails with the `find_ocx:` reason. |
| `find_not_found_plain_and_quiet_do_not_fail/cmake-<version>` | Plain and QUIET calls do not fail, set no result and download nothing (the server sees no request). |
| `find_bootstrap_on_permits_the_download/cmake-<version>` | `OCX_BOOTSTRAP=ON` permits the download through the find module. |
| `find_bootstrap_off_forbids_the_download/cmake-<version>` | `OCX_BOOTSTRAP=OFF` is not found, not fatal, through the find module. |
| `find_rejected_explicit_executable_stays_fatal/cmake-<version>` | A rejected `OCX_EXECUTABLE` is fatal even for a QUIET, non-REQUIRED call. |
| `find_rejected_binary_pair_stays_fatal/cmake-<version>` | A rejected `OCX_INSTALL_BINARY` pair is fatal likewise. |
| `find_rejected_inherited_pin_stays_fatal/cmake-<version>` | A rejected inherited `OCX_BINARY_PIN` is fatal likewise. |
| `find_script_mode/cmake-<version>` | `find_package(ocx)` under `cmake -P`. |
| `find_script_mode_not_found/cmake-<version>` | The same, not found: REQUIRED fails under `cmake -P`. |
| `find_include_by_module_path/cmake-<version>` | `include(ocx)` by name through `CMAKE_MODULE_PATH`, the way a consumer writes it. |


# Port of the commands and self-update suites

The scratch suites of the package commands (96 cases of `cases.sh`), the top-level include surfaces (53 cases of
`surfaces.sh`) and the self-update (44 `t_su_*` cases) run as CTest tests too: `tests/cases_tools.py`,
`tests/cases_surfaces.py` and `tests/cases_selfupdate.py`, once per CMake binary.

Summary: 193 of 193 ported; 30 skipped on Windows, 2 on macOS, none on Linux (all in the table below);
8 cases added (below). A skip is registered, never a pass.

What the port changed, the same for every case:

- **Packages come from a warm store.** One store per test run, `build/warm/ocx-home`, is filled by the CTest fixture
  `warm_store/setup` (`ocx pull -g` of every group of the fixture projects `basic`, `pipx` and `surf`, a first
  download, so a 1500 s limit). A case marked "warm store" reads it through `OCX_HOME`; a case marked "downloads
  into a store of its own" is the cold first use and has a limit of its own. Cases that only run `ocx status` need
  no store.
- **The fixture projects** (`tests/fixtures/projects/`) are committed with the `ocx.toml` and the lock the canary
  made. The Python group of `surf` is the slim build `python-build-standalone:slim-3.14.9` (108 MB, a build for
  every runner), the compiler is zig. A package is named `declared@digest` with the digest of the lock for the host
  platform (`T.pkg_id`), because the scratch digests were Linux-only.
- **Inner builds use Ninja** (the scratch suite used the default generator, so "Error N" lines are gone from the
  assertions): the stdout and stderr of a build step, and its exit code, are captured by `tests/projects/runcap.py`.
  `run_form_other_generator` runs the run form through Makefiles (Visual Studio on Windows).
- **A stand-in for ocx** (the logging and intercepting wrapper) is a POSIX shell script, so the cases that need
  one are skipped on Windows. Cases that only read the log where it exists (`wrap(optional=True)`) run there with
  the log assertions left out.
- **Negative cases** assert the exit status and the `find_ocx: ...` text together, as in the first table.
- **The self-update cases** serve their releases from the fixture server (`/rel/<name>/v<version>/`), whose
  `ocx.cmake` is the module under test with another version stamp. Every refusal after a download demands a clean
  module directory: `__ocx_fetch(... CLEAN <dir>)` removes the staging directory before it refuses, so the two
  cases that accepted a leftover (`su_redirect_to_http`, and the staging check of `su_tampered_*`) now demand none.

## Skips per platform

| Platform | Cases | Reason |
|---|---|---|
| Macos | `su_rollback_fails_keeps_old_copies`, `su_rollback_restores_first_file` | the rename shim is an LD_PRELOAD library, so Linux only. |
| Windows | `su_unwritable_directory` | a directory mode cannot be made read-only for its owner on Windows. |
| Windows | `calls_get_entries`, `calls_get_policy`, `calls_run_form_only_status`, `calls_targets_status_and_env`, `defaults_environment`, `error_75_no_retry`, `error_env_call`, `error_exit_code_only`, `error_lock_slugs`, `error_not_json`, `error_timeout`, `error_unknown_code_and_slug`, `lock_three_configures`, `package_subdir_policy_run`, `package_targets_lazy`, `root_bad_platform`, `root_edges`, `root_platform`, `status_per_file`, `targets_empty_report`, `targets_isolation`, `targets_tolerant_report`, `surf_prefix_deduplicated`, `surf_provider_digest_join`, `surf_provider_missing_rows` | a shell script cannot stand in for ocx.exe, and no portable fake binary exists on Windows. |
| Windows | `surf_try_compile` | no C compiler on the scrubbed PATH of a Windows runner. |
| Windows | `surf_compiler_makefiles` | the platform has no make program on its PATH. |
| Windows | `su_rollback_fails_keeps_old_copies`, `su_rollback_restores_first_file` | the rename shim is an LD_PRELOAD library, so Linux only. |

Four cases skip at run time: `su_rollback_*` and `surf_try_compile` where no C compiler is on `PATH`,
`su_unwritable_directory` for the superuser, and `run_form_other_generator` on a Windows runner where
CMake knows none of the Visual Studio generators the runner has.

## Cases

### The package commands (`cases.sh`, 96 cases)

| Scratch case | CTest name | Status | Note |
|---|---|---|---|
| `add_test` | `add_test/cmake-<version>` | ported | reads the warm store |
| `bad_names` | `bad_names/cmake-<version>` | ported |  |
| `cache_clean` | `cache_clean/cmake-<version>` | ported | reads the warm store |
| `calls_get_entries` | `calls_get_entries/cmake-<version>` | skipped on Windows | reads the warm store; fixture server |
| `calls_get_policy` | `calls_get_policy/cmake-<version>` | skipped on Windows | reads the warm store |
| `calls_run_form_only_status` | `calls_run_form_only_status/cmake-<version>` | skipped on Windows |  |
| `calls_targets_status_and_env` | `calls_targets_status_and_env/cmake-<version>` | skipped on Windows | reads the warm store |
| `cold_first_use` | `cold_first_use/cmake-<version>` | ported | downloads into a store of its own |
| `cold_lazy_mode` | `cold_lazy_mode/cmake-<version>` | ported | downloads into a store of its own |
| `command_not_found_65` | `command_not_found_65/cmake-<version>` | ported | reads the warm store |
| `defaults_environment` | `defaults_environment/cmake-<version>` | skipped on Windows |  |
| `empty_argument` | `empty_argument/cmake-<version>` | ported |  |
| `empty_keyword_lists` | `empty_keyword_lists/cmake-<version>` | ported | reads the warm store |
| `error_75_no_retry` | `error_75_no_retry/cmake-<version>` | skipped on Windows |  |
| `error_env_call` | `error_env_call/cmake-<version>` | skipped on Windows |  |
| `error_exit_code_only` | `error_exit_code_only/cmake-<version>` | skipped on Windows |  |
| `error_lock_slugs` | `error_lock_slugs/cmake-<version>` | skipped on Windows |  |
| `error_not_json` | `error_not_json/cmake-<version>` | skipped on Windows |  |
| `error_timeout` | `error_timeout/cmake-<version>` | skipped on Windows |  |
| `error_unknown_code_and_slug` | `error_unknown_code_and_slug/cmake-<version>` | skipped on Windows |  |
| `execute_process` | `execute_process/cmake-<version>` | ported | reads the warm store |
| `exit_code_reaches_build` | `exit_code_reaches_build/cmake-<version>` | ported | reads the warm store |
| `file_default_and_directory` | `file_default_and_directory/cmake-<version>` | ported |  |
| `function_and_subdir` | `function_and_subdir/cmake-<version>` | ported | reads the warm store |
| `get_run_unknown` | `get_run_unknown/cmake-<version>` | ported |  |
| `inherit_child_and_cache` | `inherit_child_and_cache/cmake-<version>` | ported | reads the warm store |
| `lock_reconfigures_build` | `lock_reconfigures_build/cmake-<version>` | ported | reads the warm store |
| `lock_three_configures` | `lock_three_configures/cmake-<version>` | skipped on Windows |  |
| `missing_lock` | `missing_lock/cmake-<version>` | ported |  |
| `missing_project_file` | `missing_project_file/cmake-<version>` | ported |  |
| `no_project_only_for_project` | `no_project_only_for_project/cmake-<version>` | ported |  |
| `offline_warm` | `offline_warm/cmake-<version>` | ported | reads the warm store |
| `package_bad_names` | `package_bad_names/cmake-<version>` | ported |  |
| `package_needs_packages` | `package_needs_packages/cmake-<version>` | ported |  |
| `package_run_form` | `package_run_form/cmake-<version>` | ported | reads the warm store |
| `package_subdir_policy_run` | `package_subdir_policy_run/cmake-<version>` | skipped on Windows | reads the warm store |
| `package_targets_lazy` | `package_targets_lazy/cmake-<version>` | skipped on Windows | downloads into a store of its own |
| `package_tools_needs_targets` | `package_tools_needs_targets/cmake-<version>` | ported |  |
| `platform_without_root` | `platform_without_root/cmake-<version>` | ported |  |
| `policy_bad_args` | `policy_bad_args/cmake-<version>` | ported |  |
| `prefix_ca` | `prefix_ca/cmake-<version>` | ported | fixture server |
| `prefix_default` | `prefix_default/cmake-<version>` | ported |  |
| `prefix_ocx_args_environment` | `prefix_ocx_args_environment/cmake-<version>` | ported |  |
| `prefix_options` | `prefix_options/cmake-<version>` | ported |  |
| `prefix_override` | `prefix_override/cmake-<version>` | ported |  |
| `prefix_package` | `prefix_package/cmake-<version>` | ported |  |
| `prefix_package_default` | `prefix_package_default/cmake-<version>` | ported |  |
| `prefix_policy` | `prefix_policy/cmake-<version>` | ported |  |
| `quiet_ambient` | `quiet_ambient/cmake-<version>` | ported | reads the warm store |
| `removed_floating` | `removed_floating/cmake-<version>` | ported |  |
| `removed_ocx_index` | `removed_ocx_index/cmake-<version>` | ported |  |
| `removed_pull` | `removed_pull/cmake-<version>` | ported |  |
| `removed_refresh` | `removed_refresh/cmake-<version>` | ported |  |
| `root_bad_platform` | `root_bad_platform/cmake-<version>` | skipped on Windows |  |
| `root_deferred_refused` | `root_deferred_refused/cmake-<version>` | ported | downloads into a store of its own |
| `root_dir_dropped` | `root_dir_dropped/cmake-<version>` | ported | reads the warm store |
| `root_edges` | `root_edges/cmake-<version>` | skipped on Windows |  |
| `root_platform` | `root_platform/cmake-<version>` | skipped on Windows | reads the warm store |
| `root_prefix_rule` | `root_prefix_rule/cmake-<version>` | ported | reads the warm store |
| `root_python3` | `root_python3/cmake-<version>` | ported | reads the warm store |
| `script_mode` | `project_script_mode/cmake-<version>` | ported | renamed to `project_script_mode`: `script_mode` is a bootstrap case; reads the warm store |
| `script_root_refused` | `script_root_refused/cmake-<version>` | ported |  |
| `script_targets_refused` | `script_targets_refused/cmake-<version>` | ported |  |
| `semi_ca_and_command` | `semi_ca_and_command/cmake-<version>` | ported |  |
| `semi_default_variable` | `semi_default_variable/cmake-<version>` | ported |  |
| `semi_exec_option` | `semi_exec_option/cmake-<version>` | ported |  |
| `semi_file` | `semi_file/cmake-<version>` | ported |  |
| `semi_in_source_dir` | `semi_in_source_dir/cmake-<version>` | ported |  |
| `semi_lazy_mode` | `semi_lazy_mode/cmake-<version>` | ported |  |
| `semi_ocx_path` | `semi_ocx_path/cmake-<version>` | ported |  |
| `semi_package_id` | `semi_package_id/cmake-<version>` | ported |  |
| `semi_source_dir_default_file` | `semi_source_dir_default_file/cmake-<version>` | ported |  |
| `stale_lock` | `stale_lock/cmake-<version>` | ported |  |
| `status_not_a_report` | `status_not_a_report/cmake-<version>` | ported |  |
| `status_per_file` | `status_per_file/cmake-<version>` | skipped on Windows | downloads into a store of its own |
| `targets_basic` | `targets_basic/cmake-<version>` | ported | reads the warm store |
| `targets_empty_report` | `targets_empty_report/cmake-<version>` | skipped on Windows |  |
| `targets_entrypoint` | `targets_entrypoint/cmake-<version>` | ported | reads the warm store |
| `targets_environment_lazy` | `targets_environment_lazy/cmake-<version>` | ported | reads the warm store |
| `targets_groups` | `targets_groups/cmake-<version>` | ported | reads the warm store |
| `targets_isolation` | `targets_isolation/cmake-<version>` | skipped on Windows |  |
| `targets_lazy_shim_needs_pin` | `targets_lazy_shim_needs_pin/cmake-<version>` | ported | reads the warm store |
| `targets_lazy_warns_once` | `targets_lazy_warns_once/cmake-<version>` | ported | reads the warm store |
| `targets_name_collision` | `targets_name_collision/cmake-<version>` | ported | reads the warm store |
| `targets_ocx_name` | `targets_ocx_name/cmake-<version>` | ported |  |
| `targets_package` | `targets_package/cmake-<version>` | ported | reads the warm store |
| `targets_second_directory` | `targets_second_directory/cmake-<version>` | ported | reads the warm store |
| `targets_tolerant_report` | `targets_tolerant_report/cmake-<version>` | skipped on Windows |  |
| `targets_tools_filter` | `targets_tools_filter/cmake-<version>` | ported | reads the warm store |
| `targets_unknown_tool` | `targets_unknown_tool/cmake-<version>` | ported | reads the warm store |
| `tool_binding_of_other_group` | `tool_binding_of_other_group/cmake-<version>` | ported |  |
| `unknown_group` | `unknown_group/cmake-<version>` | ported |  |
| `unknown_tool` | `unknown_tool/cmake-<version>` | ported |  |
| `verify_allowed` | `verify_allowed/cmake-<version>` | ported | reads the warm store |
| `verify_dropped` | `verify_dropped/cmake-<version>` | ported | reads the warm store |
| `yanked_allowed` | `yanked_allowed/cmake-<version>` | ported | reads the warm store |

### The top-level include surfaces (`surfaces.sh`, 53 cases)

| Scratch case | CTest name | Status | Note |
|---|---|---|---|
| `ca_cap_refused` | `ca_cap_refused/cmake-<version>` | ported | fixture server |
| `ca_cap_refused_toolchain` | `ca_cap_refused_toolchain/cmake-<version>` | ported | fixture server |
| `ca_empty_variable_forwards_nothing` | `ca_empty_variable_forwards_nothing/cmake-<version>` | ported | fixture server |
| `surf_both_other_groups` | `surf_both_other_groups/cmake-<version>` | ported | reads the warm store |
| `surf_both_share_env` | `surf_both_share_env/cmake-<version>` | ported | reads the warm store |
| `surf_cache_clean` | `surf_cache_clean/cmake-<version>` | ported | reads the warm store |
| `surf_caller_entries_kept` | `surf_caller_entries_kept/cmake-<version>` | ported | reads the warm store |
| `surf_compiler_makefiles` | `surf_compiler_makefiles/cmake-<version>` | skipped on Windows | reads the warm store |
| `surf_compiler_ninja` | `surf_compiler_ninja/cmake-<version>` | ported | reads the warm store |
| `surf_compiler_twice` | `surf_compiler_twice/cmake-<version>` | ported | reads the warm store |
| `surf_env_untouched` | `surf_env_untouched/cmake-<version>` | ported | reads the warm store |
| `surf_file_relative` | `surf_file_relative/cmake-<version>` | ported | reads the warm store |
| `surf_find_program` | `surf_find_program/cmake-<version>` | ported | reads the warm store |
| `surf_find_program_system_without` | `surf_find_program_system_without/cmake-<version>` | ported |  |
| `surf_groups_required` | `surf_groups_required/cmake-<version>` | ported |  |
| `surf_prefix_deduplicated` | `surf_prefix_deduplicated/cmake-<version>` | skipped on Windows | reads the warm store |
| `surf_preset` | `surf_preset/cmake-<version>` | ported | reads the warm store |
| `surf_provide_other_method` | `surf_provide_other_method/cmake-<version>` | ported |  |
| `surf_provider_after_project` | `surf_provider_after_project/cmake-<version>` | ported |  |
| `surf_provider_before_project` | `surf_provider_before_project/cmake-<version>` | ported |  |
| `surf_provider_case_sensitive` | `surf_provider_case_sensitive/cmake-<version>` | ported |  |
| `surf_provider_chain` | `surf_provider_chain/cmake-<version>` | ported | reads the warm store |
| `surf_provider_digest_join` | `surf_provider_digest_join/cmake-<version>` | skipped on Windows |  |
| `surf_provider_dir_dropped` | `surf_provider_dir_dropped/cmake-<version>` | ported | reads the warm store |
| `surf_provider_falls_through` | `surf_provider_falls_through/cmake-<version>` | ported |  |
| `surf_provider_lazy_refused` | `surf_provider_lazy_refused/cmake-<version>` | ported | downloads into a store of its own |
| `surf_provider_missing_lock` | `surf_provider_missing_lock/cmake-<version>` | ported |  |
| `surf_provider_missing_rows` | `surf_provider_missing_rows/cmake-<version>` | skipped on Windows |  |
| `surf_provider_other_group` | `surf_provider_other_group/cmake-<version>` | ported |  |
| `surf_provider_overrides_root` | `surf_provider_overrides_root/cmake-<version>` | ported | reads the warm store |
| `surf_provider_python3` | `surf_provider_python3/cmake-<version>` | ported | reads the warm store |
| `surf_provider_quiet` | `surf_provider_quiet/cmake-<version>` | ported | reads the warm store |
| `surf_provider_script` | `surf_provider_script/cmake-<version>` | ported |  |
| `surf_provider_second_call` | `surf_provider_second_call/cmake-<version>` | ported |  |
| `surf_provider_stale` | `surf_provider_stale/cmake-<version>` | ported |  |
| `surf_provider_subdirectory` | `surf_provider_subdirectory/cmake-<version>` | ported |  |
| `surf_provider_unknown_group` | `surf_provider_unknown_group/cmake-<version>` | ported |  |
| `surf_provider_version_quiet` | `surf_provider_version_quiet/cmake-<version>` | ported | reads the warm store |
| `surf_provider_version_required` | `surf_provider_version_required/cmake-<version>` | ported | reads the warm store |
| `surf_provide_without_provider` | `surf_provide_without_provider/cmake-<version>` | ported |  |
| `surf_removed_name` | `surf_removed_name/cmake-<version>` | ported |  |
| `surf_semicolon_refused` | `surf_semicolon_refused/cmake-<version>` | ported |  |
| `surf_toolchain_after_project` | `surf_toolchain_after_project/cmake-<version>` | ported |  |
| `surf_toolchain_before_project` | `surf_toolchain_before_project/cmake-<version>` | ported |  |
| `surf_toolchain_lazy_never` | `surf_toolchain_lazy_never/cmake-<version>` | ported | reads the warm store |
| `surf_toolchain_lazy_refused` | `surf_toolchain_lazy_refused/cmake-<version>` | ported | downloads into a store of its own |
| `surf_toolchain_missing_lock` | `surf_toolchain_missing_lock/cmake-<version>` | ported |  |
| `surf_toolchain_script` | `surf_toolchain_script/cmake-<version>` | ported |  |
| `surf_toolchain_second_call` | `surf_toolchain_second_call/cmake-<version>` | ported |  |
| `surf_toolchain_stale` | `surf_toolchain_stale/cmake-<version>` | ported |  |
| `surf_toolchain_subdirectory` | `surf_toolchain_subdirectory/cmake-<version>` | ported |  |
| `surf_toolchain_unknown_group` | `surf_toolchain_unknown_group/cmake-<version>` | ported |  |
| `surf_try_compile` | `surf_try_compile/cmake-<version>` | skipped on Windows | reads the warm store |

### The self-update (`t_su_*`, 44 cases)

| Scratch case | CTest name | Status | Note |
|---|---|---|---|
| `su_404_final` | `su_404_final/cmake-<version>` | ported | fixture server |
| `su_500_retried` | `su_500_retried/cmake-<version>` | ported | fixture server |
| `su_absolute_path` | `su_absolute_path/cmake-<version>` | ported | fixture server |
| `su_api_404` | `su_api_404/cmake-<version>` | ported | fixture server |
| `su_api_bad` | `su_api_bad/cmake-<version>` | ported | fixture server |
| `su_api_record_size_cap` | `su_api_record_size_cap/cmake-<version>` | ported | fixture server |
| `su_bad_module_version` | `su_bad_module_version/cmake-<version>` | ported | fixture server |
| `su_bad_tags` | `su_bad_tags/cmake-<version>` | ported | fixture server |
| `su_command_form` | `su_command_form/cmake-<version>` | ported | fixture server |
| `su_configure_refused` | `su_configure_refused/cmake-<version>` | ported | fixture server |
| `su_environment_knobs` | `su_environment_knobs/cmake-<version>` | ported | fixture server |
| `su_flaky_then_ok` | `su_flaky_then_ok/cmake-<version>` | ported | fixture server |
| `su_happy` | `su_happy/cmake-<version>` | ported | fixture server |
| `su_http_url` | `su_http_url/cmake-<version>` | ported | fixture server |
| `su_include_makes_no_request` | `su_include_makes_no_request/cmake-<version>` | ported | fixture server |
| `su_latest_via_api` | `su_latest_via_api/cmake-<version>` | ported | fixture server |
| `su_mirror_needs_version` | `su_mirror_needs_version/cmake-<version>` | ported | fixture server |
| `su_module_path_with_semicolon` | `su_module_path_with_semicolon/cmake-<version>` | ported | fixture server |
| `su_no_module_version` | `su_no_module_version/cmake-<version>` | ported | fixture server |
| `su_older_installed_by_explicit_version` | `su_older_installed_by_explicit_version/cmake-<version>` | ported | fixture server |
| `su_older_refused_without_version` | `su_older_refused_without_version/cmake-<version>` | ported | fixture server |
| `su_prerelease_below_its_release` | `su_prerelease_below_its_release/cmake-<version>` | ported | fixture server |
| `su_query_reaches_every_request` | `su_query_reaches_every_request/cmake-<version>` | ported | fixture server |
| `su_redirect_to_http` | `su_redirect_to_http/cmake-<version>` | ported | fixture server |
| `su_redirect_to_https_followed` | `su_redirect_to_https_followed/cmake-<version>` | ported | fixture server |
| `su_refused_connection` | `su_refused_connection/cmake-<version>` | ported | fixture server |
| `su_rollback_fails_keeps_old_copies` | `su_rollback_fails_keeps_old_copies/cmake-<version>` | skipped on Macos, Windows | fixture server |
| `su_rollback_restores_first_file` | `su_rollback_restores_first_file/cmake-<version>` | skipped on Macos, Windows | fixture server |
| `su_same_version_installs` | `su_same_version_installs/cmake-<version>` | ported | fixture server |
| `su_stale_staging_wiped` | `su_stale_staging_wiped/cmake-<version>` | ported | fixture server |
| `su_sums_binary_mode_accepted` | `su_sums_binary_mode_accepted/cmake-<version>` | ported | fixture server |
| `su_sums_strict` | `su_sums_strict/cmake-<version>` | ported | fixture server |
| `su_tag_must_equal_module_version` | `su_tag_must_equal_module_version/cmake-<version>` | ported | fixture server |
| `su_tampered_findocx` | `su_tampered_findocx/cmake-<version>` | ported | fixture server |
| `su_tampered_module` | `su_tampered_module/cmake-<version>` | ported | fixture server |
| `su_unsavable_pair_stays` | `su_unsavable_pair_stays/cmake-<version>` | ported | fixture server |
| `su_unwritable_directory` | `su_unwritable_directory/cmake-<version>` | skipped on Windows | fixture server |
| `su_updated_copy_handshake` | `su_updated_copy_handshake/cmake-<version>` | ported | fixture server |
| `su_url_bad_characters` | `su_url_bad_characters/cmake-<version>` | ported | fixture server |
| `su_url_no_host` | `su_url_no_host/cmake-<version>` | ported | fixture server |
| `su_url_trailing_slash_and_fragment` | `su_url_trailing_slash_and_fragment/cmake-<version>` | ported | fixture server |
| `su_url_with_at` | `su_url_with_at/cmake-<version>` | ported | fixture server |
| `su_version_without_v` | `su_version_without_v/cmake-<version>` | ported | fixture server |
| `su_without_findocx` | `su_without_findocx/cmake-<version>` | ported | fixture server |

## Added

| CTest name | What it proves |
|---|---|
| `run_form_ninja/cmake-<version>` | The run form through Ninja: `${dev_RUN} ninja --version` in a custom target. |
| `run_form_other_generator/cmake-<version>` | The same through Unix Makefiles, or Visual Studio 17 2022 on Windows (a skip when absent). |
| `project_path_with_space/cmake-<version>` | A project path with a space: configure, build and `add_test` with the run form. |
| `offline_cold_fails/cmake-<version>` | `OCX_ARGS=--offline` on a cold store: the run form fails at first use with ocx's own error and installs nothing, the target form fails the configure. |
| `status_not_json/cmake-<version>` | `ocx status` printing text is a refusal that names no group list (a split of `status_not_a_report`). |
| `surf_compiler_env_bare_fails/cmake-<version>` | A compiler named `CC=zig cc` in a preset's `environment` is not found: CMake looks `CC` up on the process `PATH`, not on `CMAKE_PROGRAM_PATH`. |
| `surf_compiler_env_absolute/cmake-<version>` | `CC` with the absolute link path configures twice without `--fresh`, at the price of hard-coding the link layout. |
| `surf_provider_digest_join_real/cmake-<version>` | The digest join of `ocx_dependency_provider` without a fake ocx (runs on Windows): the zig binding of another group adds no row to `Python3_ROOT`. |
| `surf_compiler_preamble_recipe/cmake-<version>` | The documented recipe: the include file names the compiler after `ocx_toolchain`; a second preset configure needs no `--fresh`, and the program builds and runs. |

`offline_warm` (ported, in the table) is the replacement of the `Offline determinism` CI job of the 0.6 module: a
warm store, `OCX_ARGS=--offline` and proxies that refuse every connection, so a configure or a build that reaches
for the network fails. `strace` is not needed.
