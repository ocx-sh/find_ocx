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
