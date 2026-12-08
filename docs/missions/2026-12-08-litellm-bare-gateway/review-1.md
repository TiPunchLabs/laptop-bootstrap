VERDICT: CHANGES_REQUESTED
Version: 487f9af059e241a72d5fd9c51b61b3e6a340aa64

## Findings

- F1 [major] bin/litellm-check.sh:15 — The script does not disable inherited xtrace. With exported tracing shell options, or invocation through `bash -x`, line 55 traces the master-key assignment and line 32 traces the authorization-header construction. Redirecting the child commands' stderr does not protect the parent assignment trace. An isolated options-only probe confirmed tracing remains enabled; no secret was accessed. This violates the brief's highest-priority secret-hygiene requirement. Disable tracing before any sensitive operation, keep it disabled, and verify stderr contains no synthetic credential under inherited tracing and explicit traced invocation.
- F2 [major] bin/litellm-check.sh:86 — Inspection failures can be reported as success. The volume inspection is informational even when it returns `error`; a failed port-list command still supplies a zero line count to `want`, which accepts it despite pipefail. Missing or malformed JSON fields also yield `parse_error` through informational count outputs without incrementing `fails` (lines 65, 68, 71). An isolated probe using the actual `want`/`jcount` definitions returned exit 0, `model_info_count=parse_error`, `db_published_ports=0`, and `failure_count=0`. Preserve and check command exit statuses, require a valid DB mount and parseable counts, and fail on inspection/parsing errors. Counts may remain informational as to whether they are zero after Terraform, but their measurement must succeed. Treat unavailable firewall observations explicitly rather than making an unqualified aggregate success claim.
- F3 [major] roles/litellm/README.md:433 — The rollback's first step reverts the entire merge, which also removes the newly introduced `bin/litellm-check.sh` and `litellm-check` Makefile target. Its third step therefore cannot run. The same broken instruction appears in report.md §4. The retained VM rollback output establishes restored data, but cannot prove this literal Git-based procedure. Document and rehearse a rollback with a filtered validation command that actually exists after the revert, or explicitly retain the check tooling through the rollback. This fails the requested operational documentation/rollback check.

## Acceptance criteria

Statuses below apply to the complete mission, including the laptop where required. VM evidence is distinguished from independently rerun checks. No runtime, secret-access, Make, Ansible, or Docker command was executed by this reviewer.

| AC | Status | Proof on the reviewed version |
|---|---|---|
| AC1 | NOT_VERIFIED | VM evidence: `smoke-9-final-emptyvol.log` has failed=0; bump `smoke-11-bump-run1.log` has failed=0. `check-vm-bump.txt` reports readiness 200 and DB connected on a fresh bump-specific volume. Laptop remains pending owner execution, accurately stated in the report. |
| AC2 | NOT_VERIFIED | VM filtered checks report protected `/model/info` 401 without auth and 200 with auth. Laptop pending; F1/F2 must be corrected before relying on the owner-run check. |
| AC3 | NOT_VERIFIED | Pinned diff removes provider injection and model catalogue; template contains no model list and tasks create no application resources. VM checks report zero models/keys and provider environment count zero. Laptop pending. Final zero-user state after the UI probe is not established by the retained evidence. |
| AC4 | NOT_VERIFIED | Template enables `general_settings.store_model_in_db: true`; both retained source excerpts show the corresponding configuration read and management endpoint gates at the cited version-specific lines. VM checks report the effective boolean true. Laptop pending; no model write test required in this mission. |
| AC5 | NOT_VERIFIED | `smoke-12-bump-run2.log`: changed=0, failed=0. `check-vm-bump.txt`: authenticated read 200 after restart, same bump-specific volume. Older-version final run/restart evidence likewise retains its volume. Laptop pending. |
| AC6 | NOT_VERIFIED | Diff leaves bind scope, allowlist and filter integration unchanged; DB container has no published-port declaration. VM evidence reports zero published DB ports, active firewall unit and three chain lines. Laptop pending; reverse-proxy policy is explicitly outside this repository. F2 prevents treating inspection failure as proof. |
| AC7 | NOT_VERIFIED | Independently rerun shell syntax, shellcheck and shfmt all pass. Provision/redeploy/Terraform documentation is present, but F3 breaks documented rollback validation. Full repository-check successes are asserted in the report; their detailed logs are absent from the named evidence directory and prohibited commands were not rerun. |
| AC-SAFE | NOT_VERIFIED | Recorded baseline/final main-tree fingerprints match. Diff preserves old-volume data and preflights; retained VM fingerprints show old-volume preservation across redeploy/restart. No vault was opened during this review. F1 leaves a secret-disclosure path in the delivered check. The reported earlier vault-script incident and hook results cannot be independently established from the supplied filtered files. |

## Commands run

All commands ran with exit 0 unless stated otherwise. Reads were limited to instructions, permitted source, mission documents and filtered evidence. Address/host details were redacted before displaying source/evidence extracts.

- `git rev-parse HEAD` → exit 0; exact brief SHA.
- `git diff --stat e5ddb31...487f9af059e241a72d5fd9c51b61b3e6a340aa64` → exit 0; 16 changed files.
- Python/subprocess filtered `git diff` over the check, Makefile, role, public vars and smoke configuration → exit 0; independently inspected removal of catalogue/provider keys, new volume, strict environment comparison and digest bump.
- `git status --short` → exit 0; only the untracked review brief before writing this review.
- Python/subprocess `git diff --quiet <reviewed SHA> -- <reviewed paths>` → exit 0; inspected source/report match the named commit.
- Read `roles/litellm/vars/main.yml` → exit 0; role and check both use digest-only image references, so the check's image-reference construction is consistent.
- `bash -n bin/litellm-check.sh` → exit 0.
- `shellcheck bin/litellm-check.sh` → exit 0, no findings.
- `shfmt -d bin/litellm-check.sh` → exit 0, no differences.
- Python in-memory isolated Bash probes using extracted `out`/`want`/`jcount` definitions and the script's shell-options prefix → exit 0; reproduced F1/F2 without running the script or any Docker/network/secret command.
- `git cat-file -e e5ddb31:bin/litellm-check.sh` through a captured subprocess → exit 128 (expected absence); confirms the rollback base lacks the newly added check. Probe driver exit 0.
- Python filtered reads of VM check files, source excerpts, smoke recap lines, UI probes and saved snapshot fingerprints → exit 0; evidence assessed as described above.

## Not checked

- No laptop/VM runtime commands, network access, full test suite, Make target, Ansible command, vault/password helper, environment dump or Docker command: excluded by the brief/project review rules.
- No fresh main-checkout snapshot: the prescribed snapshot would read the owner's vault change, which this brief forbids. Only saved fingerprints were compared.
- Report §8's branch switch/pull/autostash rehearsal: no retained rehearsal evidence was supplied; the reviewer did not mutate the owner's checkout. The sequence avoids an explicit reset or discard, but preservation/conflict handling is not independently proven.
- Latest-release/date/release-note claims and registry digest provenance were not independently queried: project review rules forbid network access. The pin is structurally consistent with the role and retained image/source evidence.

## Reservations

- Report honestly separates VM proof from the pending laptop run. Its version line still names an older report commit rather than the reviewed PR head; update it when finalizing.
- Report §6 appropriately warns that a newly released version has limited soak time, that a database created by the newer version may not support downgrade, and that fresh-volume fallback differs from reattaching the untouched older volume. The retained evidence supports fresh-volume deployment, not populated-database migration.
- Report §7 explicitly discloses the forbidden vault-helper invocation and failed decryption. Retained files do not independently establish its full command history or the assertion that no secret was shown; that uncertainty must not be presented as independently verified safety.
- The UI probe with environment login enabled starts with zero users; the subsequent disabled-login probe reports one admin user. This demonstrates that the probe itself changes database state, so these files do not prove a final empty-user catalogue. This does not show that the Ansible role creates users.
