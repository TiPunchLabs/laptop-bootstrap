# Review 1 — laptop-bootstrap/2026-11-18-keepassxc-ppa

VERDICT: CHANGES_REQUESTED
Version: 6a3d383cbe73cb61b7f123fb05931947dad349ae01c73b5f2a72c7ec34a483a7

The working-tree patch and saved `evidence/change.patch` both match this hash. The untracked mission documents and evidence were reviewed separately; they are not covered by the patch hash.

## Findings

- F1 [major] roles/keepassxc/tasks/main.yml:73 — `state: latest` contradicts approved PLAN.md §6.2 step 6, which explicitly requires `present` to avoid upgrades outside the normal update policy. It is technically consistent with following upstream and fixes the initial noble migration, but it also changes ongoing upgrade policy. The report discloses this correctly, yet calls AC2 VERIFIED and treats owner acceptance as optional. Expected fix: obtain and record the owner's explicit acceptance of this policy change, or implement the approved steady-state policy with a separately scoped initial migration. Until resolved, mark AC2 unfulfilled. Do not simply replace `latest` with `present` and lose the noble migration.
- F2 [minor] docs/missions/2026-11-18-keepassxc-ppa/report.md:92 — The rollback instruction says removing the role include OR restoring `keepassxc` to `bootstrap_packages` prevents the PPA returning. Restoring the package list alone leaves the include active: the next full run recreates the source and upgrades back to the PPA. The same incorrect alternative appears in roles/keepassxc/README.md:50. Expected fix: require disabling/removing the include; restoring distro package management can be an additional step. Keep the noble and resolute rollback commands clearly separated.
- F3 [minor] docs/missions/2026-11-18-keepassxc-ppa/report.md:35 — AC8 is marked VERIFIED for unchanged laptop apt state, but the supplied before/after policy files concern the VM only. No laptop before/after comparison or main/portainer worktree preservation checksum supports this claim or the preservation claims in AC-SAFE at line 37. Inspection establishes that the role does not address databases; it cannot establish the executor's complete action history. Expected fix: attach existing read-only comparison evidence where available, or qualify these historical claims as executor-reported/NOT_VERIFIED instead of independently established facts.

## AC check

| ID | Reviewer status | Proof / limit |
|---|---|---|
| AC1 | VERIFIED | PLAN.md §2 quotes resolute and noble InRelease HTTP 200 and published source versions; the resolute apt simulation resolves `2.8.0-1ppa1~resolute1`, and vm-after.txt shows the noble PPA candidate. Historical supplied evidence only; no network recheck. |
| AC2 | FAIL | Approved owner decision is recorded in mission.md. Role placement, corrected PPA, tag, Makefile, package-list removal and no pin match the plan. Explicit upgrade policy does not: F1. |
| AC3 | VERIFIED | Shared apt_keyring with full fingerprint, deb822 source with signed_by and distribution_release, cache handler flush, and tags on both bootstrap include and apply. Nested keyring tasks received the tag in smoke logs. |
| AC4 | VERIFIED | Executor logs show lint success, syntax playbook output and passing pre-commit hooks; report records exit 0. Reviewer yamllint passes. Independent Ansible reruns were blocked before analysis, as recorded below. Secret-scan coverage is not established by the pre-commit Passed line. |
| AC5 | VERIFIED | smoke-1.log: ok=25 changed=3 failed=0; smoke-2.log: ok=23 changed=0 failed=0. vm-after.txt records Installed/Candidate `2.8.0-1ppa1~noble1` from the PPA and CLI 2.8.0. Both runs skip the split-package replacement. |
| AC6 | NOT_VERIFIED | host-sim-transition.txt supports the proposed resolute transaction: one upgrade, one dependency install, removal of keepassxc-full, no KeePassXC removal without replacement. Noble upgrade is demonstrated. Actual resolute unpack/configuration, final binary ownership and second Ansible run after that transition are untested. The report's PARTIAL assessment is honest. |
| AC7 | FAIL | vm-rollback.txt supports the noble post-state (Ubuntu 2.7.6 installed/candidate and CLI 2.7.6). Resolute package downgrade is plausible from the supplied metadata but unexecuted. Persistent rollback instructions contain F2. |
| AC8 | NOT_VERIFIED | Owner instructions correctly put database backup first and include the exact tagged command, dpkg binary ownership and CLI version checks, plus the metadata/sync warning. No role task touches user databases. Historical laptop/other-worktree preservation lacks comparison evidence: F3. |
| AC9 | NOT_VERIFIED | This review covers the named patch, but acceptance remains unresolved by F1–F3. No blocker-severity finding; this is not acceptance of the final deliverable. |

## Commands run

- `git diff --binary 0b892c6 | sha256sum` → exit 0, expected hash. `sha256sum docs/missions/2026-11-18-keepassxc-ppa/evidence/change.patch` → exit 0, same hash.
- `git status --short`, `git diff HEAD`, `git log -1 --format='%h %s'`, `git branch --show-current`, `git diff --cached --stat` → exit 0 each; base 0b892c6, branch feat/keepassxc-ppa, staged diff empty, role intent-to-add and untracked mission directory present.
- `git diff --check` → exit 0, no whitespace errors.
- `.venv/bin/yamllint .` → exit 0, no diagnostics.
- Initial guarded syntax/lint invocations → exit 2 each, inherited ANSIBLE_VAULT_PASSWORD_FILE was unavailable; neither tool ran.
- `test -s /home/xgueret/.local/share/laptop-bootstrap-agent/dummy-vault-pass` → exit 0; existing dummy file available, contents not printed.
- With credential variables unset and `ANSIBLE_VAULT_PASSWORD_FILE=/home/xgueret/.local/share/laptop-bootstrap-agent/dummy-vault-pass`, `.venv/bin/ansible-playbook playbook.yml --syntax-check` → exit 5, `DEFAULT_LOCAL_TMP`: `[Errno 30] Read-only file system` creating `/home/xgueret/.ansible/tmp/ansible-local-*`.
- With the same sanitized environment and dummy file, `.venv/bin/ansible-lint --offline` → exit 3, same read-only DEFAULT_LOCAL_TMP error. No permission escalation attempted.
- `rg --files --hidden --no-ignore docs/missions/2026-11-18-keepassxc-ppa/evidence` and evidence-file reads → exit 0; inspected all supplied logs, policy files, rollback output and transition simulation.
- `git ls-files --others --exclude-standard docs/missions/2026-11-18-keepassxc-ppa` and `git check-ignore` on smoke-1.log/ansible-lint.log → exit 0; mission documents untracked, *.log evidence ignored by Git.
- Repository/rule/plan/report/role/config reads with `cat`, `nl`, `sed`, and targeted `rg` → exit 0, except an initial combined read → exit 1 because PLAN.md was sought at repository root; subsequently read successfully at the mission path. Also inspected installed Ansible command-module source and cached gitleaks hook definitions without network access.

## Not checked

- No smoke VM access, real installation, sudo, network, database access, git writes or commit. Only this review file was intentionally created/edited.
- Syntax and ansible-lint could not be independently rerun within the sandbox; executor evidence was inspected instead.
- No resolute execution, minimal-package transition, check-mode run, interrupted-transition recovery, or resolute rollback execution. The supplied rollback output is a post-state excerpt, not a complete command transcript.
- No independent verification of upstream release notes, fingerprint publication, older-client database compatibility, executor action history, or main/portainer worktree preservation.
- Pre-commit was not rerun because hooks can edit files. The cached gitleaks hook uses `--staged`; with an empty staged diff its Passed status does not prove scanning of the unstaged/intent-to-add changes or untracked mission documents. The report acknowledges the missing staged scan, but its phrase “Passed on unstaged-plus-intent-to-add files” should not be read as scan coverage.

## Reservations

- The transition design is reasonable for the reported initial `ii` split-package state: the probe runs read-only under check mode, never reports changed, and tolerates absent packages. The transaction retains normal command failure on nonzero exit. After removal, the probe guard skips subsequent transactions. Actual resolute idempotence remains unproven.
- The transition command is skipped under check mode, confirmed in installed Ansible source; a following apt preview does not simulate the combined removal/install transaction. The report appropriately avoids calling check mode validation.
- The command-instead-of-module suppression is narrow and justified by the mixed install/remove transaction. The package-latest suppression explains intent but does not resolve the owner-policy decision in F1. The transaction's changed_when relies on English apt output; it is adequate for the expected changing transaction, not independent proof of idempotence.
- Second smoke provisioning reports a PPA InRelease HTTP 503 and reuse of old indexes. Its changed=0 result establishes idempotence against cached metadata, not fresh upstream availability.
- No pin is the owner's recorded choice. Future archive versions can outrank the PPA, as documented. A future PPA upgrade also requires refreshed apt metadata; the role refreshes on repository/key changes, while normal full runs already have an update step.
- Ignored log files are available for this review but will not accompany an ordinary commit unless deliberately retained elsewhere or included. Preserve the review evidence for subsequent cycles.
