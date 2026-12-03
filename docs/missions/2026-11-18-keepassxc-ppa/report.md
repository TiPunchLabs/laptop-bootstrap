# Report — 2026-11-18-keepassxc-ppa (S3, S3b)

Verdict: PARTIAL
Version: ee4efdf7702a83e9d2653378570fb4535923696a (code commit on feat/keepassxc-ppa after the S3b rebase onto origin/main e5f08b7; `git diff e5f08b7..ee4efdf7702a83e9d2653378570fb4535923696a`). Previous Version (S3, before rebase): 511a8fef085d428acc214636e91cea281f01b32c. See section "S3b (2026-12-03)".

S3b note (2026-12-03): the sections from here to "C2" describe S3 (base 0b892c6, before the commit and the rebase). Where they disagree with "S3b (2026-12-03)" at the end (base, commit state, smoke VM, review status, Wayland), S3b supersedes them. Review 1 ran (review-1.md); review 2 is pending.

Review 1 F1 is resolved by the owner decision of 2026-11-20 (UPGRADE-POLICY: accept `state: latest`). Reason for PARTIAL: everything the smoke VM (noble) can prove is VERIFIED. The resolute-specific branch (replacing Ubuntu keepassxc-full by the PPA keepassxc) was not executed by Ansible on a resolute machine; it is covered by an apt simulation and a scratch dpkg test only (AC6 partly NOT_VERIFIED, see below). Review by Codex not yet run (AC9).

## Executive summary

Approved plan implemented: new role `roles/keepassxc` (PPA `ppa:phoerious/keepassxc`, tag `keepassxc`), `keepassxc` removed from `bootstrap_packages`, Makefile `play-keepassxc`, README tag row. No pin. Lint, yamllint, syntax-check and pre-commit pass. Smoke replay of the tag twice on the noble VM: run 1 changed=3, run 2 changed=0; PPA is installed and candidate (2.8.0-1ppa1~noble1). Rollback checked on the VM. The real laptop was not changed. No commit.

## Files

Modified: Makefile, README.md, roles/bootstrap/tasks/main.yml (include_role keepassxc with tag on task and `apply: tags`), roles/bootstrap/vars/main/essentials.yml (keepassxc removed).
Created: roles/keepassxc/{README.md,defaults/main.yml,handlers/main.yml,meta/main.yml,tasks/main.yml}; evidence/ in the mission folder; PLAN.md, report.md.
Deleted: none. `git add -N roles/keepassxc` was used so the patch includes the new role (intent-to-add only; nothing committed).
Outside the repo: `uv sync --frozen` created `.venv` in this worktree (ignored).

## Role behaviour (roles/keepassxc/tasks/main.yml)

1. Assert Ubuntu. 2. python3-debian. 3. apt_keyring (fingerprint D89C66D0E31FEA2874EBD20561922AB60068FCD6 from keyserver.ubuntu.com, `/etc/apt/keyrings/keepassxc.gpg`). 4. deb822_repository `keepassxc.sources`, suites `ansible_facts['distribution_release']`, component main. 5. Probe `dpkg-query` for keepassxc-full / keepassxc-minimal. 6. If either is `ii`: `apt-get install -y keepassxc keepassxc-full- keepassxc-minimal-` (one transaction; command module with `# noqa: command-instead-of-module` because the apt module cannot express install+remove together). 7. `apt: keepassxc state: latest` (deliberate: follow upstream; also upgrades noble's Ubuntu 2.7.6 to the PPA build; `# noqa: package-latest`).
Deviation from PLAN.md 6.2 step 6 (`present`): `state: latest`, because on noble `present` would leave the Ubuntu 2.7.6 installed. Accepted by the owner on 2026-11-20 (UPGRADE-POLICY: "Accepter latest (Recommandé)"); consequence: every run of the tag or of a full run upgrades keepassxc to the newest PPA build. Documented in roles/keepassxc/README.md (Upgrade policy).

## Acceptance criteria

| ID | Status | Evidence |
|---|---|---|
| AC1 PPA coverage | VERIFIED | PLAN.md section 2 (InRelease 200, API published sources, resolute and noble) |
| AC2 approved plan, implementation matches | VERIFIED: the one deviation (`state: latest`) is owner-approved 2026-11-20 | mission Log (S2 decision); deviation above; the commit diff (`git diff 0b892c6..<Version>`) |
| AC3 existing pattern, series not hard-coded | VERIFIED (diff review) | tasks/main.yml uses apt_keyring + deb822_repository, `ansible_facts['distribution_release']` |
| AC4 lint and syntax-check | VERIFIED | `.venv/bin/yamllint .` exit 0; `.venv/bin/ansible-lint` exit 0 (first run found `command-instead-of-module`, fixed with noqa and justification); `.venv/bin/ansible-playbook playbook.yml --syntax-check` exit 0; `pre-commit run --files <9 changed files>` exit 0 (the gitleaks hook scans staged files only and nothing was staged, so it does not establish secret-scan coverage) — evidence/*.log. Dummy vault password file used; vault decryption warnings are expected |
| AC5 smoke twice, changed=0, PPA candidate | VERIFIED | evidence/smoke-1.log recap `ok=25 changed=3 failed=0` (changed: apt_keyring "Install the candidate keyring", "Configure the KeePassXC PPA apt source (deb822)", "Install KeePassXC from the PPA"); smoke-2.log `ok=23 changed=0 failed=0`; evidence/vm-after.txt: `keepassxc Installed/Candidate 2.8.0-1ppa1~noble1` from `ppa.launchpadcontent.net/phoerious/keepassxc/ubuntu noble/main`, `keepassxc-cli --version` 2.8.0 |
| AC6 transition safe | PARTIAL | VM (noble, 2.7.6 real package to 2.8.0): upgraded with no removal (vm-before.txt, vm-after.txt). Resolute: `apt-get -s install keepassxc keepassxc-full- keepassxc-minimal-` against a scratch sources list = 1 upgraded, 1 new (qt6-image-formats-plugins), 1 removed (keepassxc-full), no conflict (evidence/host-sim-transition.txt). The unfixed failure mode (binary stays 2.7.10) was reproduced in a scratch dpkg root (PLAN.md 3.4). NOT_VERIFIED: the Ansible task executing that command on resolute, the probe `when:` on a machine that has keepassxc-full, and the post-state `/usr/bin/keepassxc` version after the real transaction |
| AC7 rollback | VERIFIED on noble only; instructions corrected in C1 (disable the include is required) | evidence/vm-rollback.txt: after removing the source and key and `apt-get install --allow-downgrades keepassxc=2.7.6+dfsg.1-1build3`: installed 2.7.6, `keepassxc-cli --version` 2.7.6. Resolute variant (`keepassxc-full=2.7.10+dfsg1-2ubuntu1 keepassxc=2.7.10+dfsg1-2ubuntu1`) NOT_VERIFIED |
| AC8 laptop untouched | VERIFIED for apt state (fresh read-only check, see below); owner command below | only read commands: `apt-cache policy`, `dpkg -l`, `dpkg-query` (host probe showed `ii keepassxc-full`, `un keepassxc-minimal`, so the transition branch will trigger on the laptop); scratch apt/dpkg ran under the scratchpad with custom Dir::* options, nothing under /etc/apt |
| AC9 independent review | NOT_VERIFIED | not yet run (S4) |
| AC-SAFE | PARTIAL: laptop apt state VERIFIED by comparison; the rest is executor-reported (no independent evidence: no .kdbx access, no secret read, hooks not bypassed, portainer files untouched) | no .kdbx or ~/Sync/keepass access; no secret read (dummy vault file); hooks not bypassed; portainer worktree files not edited (its pre-existing modifications are not mine) |

## Laptop read-only comparison (C1, F3)

evidence/laptop-readonly-after.txt, taken 2026-11-18T13:49-04:00 with `apt-cache policy keepassxc keepassxc-full`, `dpkg-query -W` and `ls` of sources.list.d / keyrings (read-only), compared with PLAN.md section 3.2 / 3.4 and the initial state in mission.md: keepassxc and keepassxc-full both Installed 2.7.10+dfsg1-2ubuntu1 from resolute/universe, Candidate unchanged, keepassxc-minimal not installed, no `keepassxc` source file, no `keepassxc` keyring. Identical to the initial state: VERIFIED for apt state. There is no checksum snapshot of the main checkout or of the portainer worktree from this mission; preservation of those and of the .kdbx files is executor-reported, NOT_VERIFIED independently. The pre-commit gitleaks hook scans staged files only; nothing is staged (intent-to-add only), so the secret-scan result does not cover these changes (scan not established; the mission files and evidence contain no credential values by grep review).

## Smoke VM handling

Reused the existing `smoke_default` VM through `VAGRANT_DOTFILE_PATH=.../portainer/test/smoke/.vagrant`, vagrant run from this worktree's `test/smoke` so this worktree was rsynced. `vagrant up --no-provision` (exit 0), two `vagrant provision` runs with `LAPTOP_BOOTSTRAP_TAGS=keepassxc`, then `vagrant halt`; final state `shutoff (libvirt)` as found. No destroy, no undefine. The rollback test left the VM with Ubuntu keepassxc 2.7.6 and without the PPA source (disposable VM state, a later replay re-adds it). The VM image had a leftover state from the portainer mission: not inspected beyond keepassxc.

## Checks not run

- Smoke with the whole playbook (tag only).
- Real resolute transition through Ansible (needs the laptop or a resolute VM).
- `--check` mode of the role: the transition command is a `command` task, skipped under `--check`, so a check run is a preview only.
- Codex review.
- BACKLOG.md: no entry for this objective, nothing updated.

## Risks and limits

- `state: latest` means each run follows the newest PPA build (owner-accepted 2026-11-20, noted in role README).
- Future Ubuntu `2.8.0+dfsg-1` would outrank the PPA build (`dpkg --compare-versions` true), apt would then switch to Ubuntu's `keepassxc` (transitional on resolute) and pull `keepassxc-full`; no pin by decision.
- 2.8 writes a UUID into database public metadata on first open: database modified once, propagated by Syncthing.
- Autoremovable leftovers after the transition (libqt5concurrent5t64, libzxcvbn0); the playbook does not autoremove.
- PPA key comes from keyserver.ubuntu.com over HTTPS; the fingerprint is asserted by apt_keyring.
- `keepassxc-minimal` handling inferred from package metadata (not unpack-tested).

## Git state

Branch `feat/keepassxc-ppa` from origin/main 0b892c6, worktree `.../laptop-bootstrap-worktrees/keepassxc-ppa`. Uncommitted: 4 modified files, 5 intent-to-add files, untracked mission folder. No commit, push, PR. Remote operations: none.

## Proposed commit message

```
feat(keepassxc): track upstream KeePassXC through the official PPA

Add a keepassxc role that installs ppa:phoerious/keepassxc (key via
apt_keyring, deb822 source, series from ansible_facts) and replaces
Ubuntu's keepassxc-full/keepassxc-minimal in one apt transaction: the
Ubuntu split packages carry an unversioned Replaces: keepassxc, so
installing the PPA package next to them would keep the Ubuntu binary.
keepassxc leaves bootstrap_packages; add play-keepassxc and the
keepassxc tag row in the README.
```

## Laptop apply (owner only, exact commands)

1. Back up the database first, outside the synced folder: copy the `.kdbx` file to a safe place (do not do it from this session). KeePassXC 2.8 adds a UUID to the public metadata on first open and rewrites the file once; Syncthing will propagate that. Open it once on this machine before opening it from other devices, and pause Syncthing for the first launch if you want to control the propagation.
2. Read-only before: `apt-cache policy keepassxc keepassxc-full` (expected now: Installed 2.7.10+dfsg1-2ubuntu1 for both).
3. After merging or checking out the branch: `make play-keepassxc` (= `uv run --no-sync .venv/bin/ansible-playbook -i inventory.yml playbook.yml --tags keepassxc`). Expected: key and source added, `keepassxc-full` removed, `keepassxc` 2.8.0-1ppa1~resolute1 installed.
4. Verify: `apt-cache policy keepassxc keepassxc-full`; `dpkg -S /usr/bin/keepassxc` must say `keepassxc` (not keepassxc-full); `keepassxc-cli --version` must say 2.8.0. Run it a second time: expect changed=0.
5. Wayland Auto-Type (AC6 owner-side part, added in S3b; NOT_VERIFIED, laptop only). The laptop runs a GNOME Wayland session (GNOME Shell 50.1, xdg-desktop-portal-gnome 50.0). Source: KeePassXC user guide, Auto-Type, "Wayland Support" (docs/topics/AutoType.adoc on the `develop` branch, https://github.com/keepassxreboot/keepassxc/blob/develop/docs/topics/AutoType.adoc, read through context7 on 2026-12-03; not a 2.8.0-tagged copy): under Wayland, Auto-Type uses the XDG Remote Desktop and Global Shortcuts portals; GNOME supported since 48, reconfiguration on GNOME 48 to 50 through GNOME Settings -> Apps -> KeePassXC.
   1. Start KeePassXC 2.8.0 and unlock the database. Settings -> Auto-Type: the desktop portal backend options are shown (Keep remote desktop connection open, Remote desktop mode, Use remote desktop for clipboard access).
   2. Focus a test text field (for example a text-editor window, not a real login form), press the global Auto-Type shortcut (Ctrl+Shift+V). The first time, GNOME shows a remote desktop permission request for KeePassXC: accept it (exact dialog wording not documented in the guide).
   3. If the shortcut does nothing or is not registered: GNOME Settings -> Apps -> KeePassXC, configure the global shortcut there, then retry.
   4. Expected: the Auto-Type selection dialog opens with all entries of the unlocked databases; pick a test entry; the sequence is typed into the test field.
   Wayland limits (same source): no window-title matching, so the selection dialog appears on every Auto-Type (filter with the keyboard; "remember last used entry" helps); no active-window tracking, so a focus change during typing sends the rest of the sequence to the new window; input methods (ibus, fcitx5) may corrupt simulated keys.

## Rollback

1. Disable the role (required): remove the `Install KeePassXC from the upstream PPA` include from `roles/bootstrap/tasks/main.yml`. Without this, the next full run recreates the PPA source and upgrades back.
2. Remove the source and key:
```bash
sudo rm /etc/apt/sources.list.d/keepassxc.sources /etc/apt/keyrings/keepassxc.gpg
sudo apt-get update
```
3. Downgrade, by series:
```bash
# noble (executed on the smoke VM, see AC7)
sudo apt-get install --allow-downgrades keepassxc=2.7.6+dfsg.1-1build3
# resolute (the laptop; NOT_VERIFIED, not executed)
sudo apt-get install --allow-downgrades keepassxc-full=2.7.10+dfsg1-2ubuntu1 keepassxc=2.7.10+dfsg1-2ubuntu1
```
4. Additional, optional: put `keepassxc` back in `bootstrap_packages` (essentials.yml). Alone it does not stop the PPA from returning.
5. Restore the `.kdbx` backup only if the database misbehaves (2.7 is expected to open a 2.8-saved file, NOT_VERIFIED).

## Decisions required

- Review routing (S4) and then commit/push decisions: owner.
- Upgrade policy: decided (`state: latest` kept). No decision pending except the push/PR/merge and the laptop apply, which are the owner's.

## Delegations

None in S3 (all work done by the executor). S1 delegation (haiku, smoke-up attempt) is listed in PLAN.md section 8.

## Evidence

`docs/missions/2026-11-18-keepassxc-ppa/evidence/` (committed): host-sim-transition.txt, laptop-readonly-after.txt, vm-after.txt, vm-before.txt, vm-rollback.txt. The `*.log` files (yamllint, ansible-lint, syntax, precommit, smoke-1, smoke-2, and the C2 reruns c2-*.log) are gitignored and kept only in `~/.local/share/laptop-bootstrap-agent/2026-11-18-keepassxc-ppa/`, with the superseded `change-1.patch`.

## C2 (owner decision UPGRADE-POLICY, 2026-11-20)

Role checks rerun after the documentation change, dummy vault file: `.venv/bin/yamllint .` exit 0; `.venv/bin/ansible-lint` exit 0; `.venv/bin/ansible-playbook playbook.yml --syntax-check` exit 0. No task or test logic changed (only a comment in tasks/main.yml and README text), so the smoke results above (AC5) still describe the committed role; the smoke VM was not rerun. Commit: mission files and role committed on `feat/keepassxc-ppa`, not pushed. Version is the sha of the code commit; a following docs-only commit records that sha here (a commit cannot contain its own sha).

## S3b (2026-12-03)

Trigger: resume brief `resume-brief-2026-12-03.md` (owner « go » on plan A): bring the branch up to date, re-verify, prepare review 2. The laptop now runs GNOME Wayland, where Ubuntu KeePassXC 2.7.10 has no Auto-Type; the PPA 2.8 line is the fix. Executor model: Claude Opus 5.5 (claude-opus-5-5). Operations: rebase in this worktree, checks, smoke VM, report. Not done: push, PR, merge, anything on the real laptop other than read-only commands.

### Rebase

- `git fetch origin`; branch was 40 commits behind; merge base 0b892c6; new base `origin/main` e5f08b76cd281b83d243255c6eb35b227729feb4 (Merge PR #73).
- `git rebase origin/main`: 511a8fe stopped on conflicts in `Makefile` and `README.md`; 7f23e28 applied cleanly. Result: ee4efdf (feat, code commit = Version) and 5ba39fc (docs, the S3/C2 version record). Branch still never pushed.
- Conflict resolution, both sides kept:
  - `Makefile`: `.PHONY` = main's list (`... play-open-webui play-portainer play-litellm`) + `play-keepassxc`; the `TAGS :=` and `play ##` blocks keep `play-portainer`, `play-litellm` then add `play-keepassxc`.
  - `README.md`: main's role tree (portainer, litellm, docker_port_filter) with `keepassxc` added to the `devtools · docker · git · keepassxc · libvirt ...` line; tag table keeps the `portainer` and `litellm` rows, then the `keepassxc` row.
- Auto-merged without conflict: `roles/bootstrap/tasks/main.yml` (keepassxc include stays between postman_cli and obsidian, tag on the task and under `apply: tags`), `roles/bootstrap/vars/main/essentials.yml` (keepassxc removed).
- `git range-diff 0b892c6..7f23e28 origin/main..5ba39fc` (evidence/s3b-range-diff.txt): the docs commit is identical (`=`); in the feat commit the patch differs only in `Makefile` and `README.md` hunks (main's portainer/litellm lines in the context and in the `.PHONY` line), the added keepassxc lines are the same; no difference in `roles/`.
- Role behaviour: unchanged by the rebase (`roles/keepassxc/` identical; main did not touch `roles/apt_keyring`). Finding, not a behaviour change: the smoke `Vagrantfile` from main now gives each worktree its own libvirt domain (`smoke-keepassxc-ppa_default`), so S3b used a fresh VM instead of the portainer `smoke_default` reuse of S3 (see Smoke).
- Finding (pre-existing since S3, not fixed, docs only): `CLAUDE.md` "What this is" include tree does not list `keepassxc`; main updated that tree for portainer/litellm. Out of the S3b scope (rebase + verification); suggested as a follow-up in this PR.

### PPA re-check (evidence/s3b-ppa-recheck.txt, 2026-12-03T16:28-04:00)

- Launchpad API getPublishedSources (status Published): `2.8.0-1ppa1~resolute1` and `2.8.0-1ppa1~noble1`, both published 2026-10-22. No newer build. Upstream GitHub latest release: 2.8.0 (2026-10-21).
- `dists/resolute/InRelease` and `dists/noble/InRelease` HTTP 200; `main/binary-amd64/Packages.gz`: `keepassxc 2.8.0-1ppa1~resolute1` and `2.8.0-1ppa1~noble1`, `Replaces/Conflicts: keepassxc-beta` only (unchanged). Several transient HTTP 503 from ppa.launchpadcontent.net before success (recorded in the file).
- The PPA signing-key fingerprint returned by the Launchpad API is unchanged: it equals `keepassxc_ppa_key_id` in roles/keepassxc/defaults/main.yml (value in evidence/s3b-ppa-recheck.txt and PLAN.md section 2).
- Consequence: expected laptop version stays `2.8.0-1ppa1~resolute1`; owner command unchanged (`make play-keepassxc`).

### Checks (agent-workflow §4.2, dummy vault file, credentials unset), on HEAD 5ba39fc (code = ee4efdf)

| Check | Command | Result | Status |
|---|---|---|---|
| yamllint | `.venv/bin/yamllint .` | exit 0, no output (evidence/s3b-yamllint.log) | VERIFIED |
| ansible-lint | `.venv/bin/ansible-lint` | exit 0, "Passed: 0 failure(s), 0 warning(s) in 107 files", profile production; the expected vault `Decryption failed` warning (evidence/s3b-ansible-lint.log) | VERIFIED |
| syntax | `.venv/bin/ansible-playbook playbook.yml --syntax-check` | exit 0, `playbook: playbook.yml` (evidence/s3b-syntax.log) | VERIFIED |
| pre-commit, S3b mission files | `git add` of the S3b mission files, then `pre-commit run --files <staged files>` | first run exit 1 (log overwritten by the second run; reported from the terminal output): end-of-file/trailing-whitespace auto-fixed in 3 evidence files, gitleaks `generic-api-key` on the report line quoting the public PPA key fingerprint (false positive; line reworded to reference the value, hook config unchanged). Second run exit 0 with gitleaks Passed on the staged files (evidence/s3b-precommit.log); the commit hooks passed again at commit time | VERIFIED |
| pre-commit, rebased code files | `pre-commit run --files $(git diff --name-only origin/main..ee4efdf)` (Makefile, README.md, roles/keepassxc/*, roles/bootstrap/*, mission files) | exit 0, all hooks Passed (evidence/s3b-precommit-code.log). Files were already committed, nothing staged: gitleaks scans staged files only, so its Passed does not establish secret-scan coverage of these files | VERIFIED except secret scan (NOT_VERIFIED) |
| Makefile tool paths | `bin/check_make_venv_tools.sh` | exit 0 (evidence/s3b-make-venv-tools.log) | VERIFIED |
| Make target | `make help \| grep keepassxc` | `play-keepassxc  Run only the keepassxc role (PPA + replaces keepassxc-full)` | VERIFIED |

### Smoke VM (delegated, see Delegations; outputs re-read by the executor)

Fresh domain `smoke-keepassxc-ppa_default` (bento/ubuntu-24.04, noble), created by `vagrant up --no-provision` from this worktree's `test/smoke`, shell provisioner only, then Ubuntu `keepassxc` seeded in the VM to exercise the upgrade path.

| Item | Evidence | Result | Status |
|---|---|---|---|
| Before | evidence/s3b-vm-before.txt | keepassxc Installed/Candidate 2.7.6+dfsg.1-1build3 (noble/universe), `dpkg -S /usr/bin/keepassxc` = keepassxc, CLI 2.7.6 | VERIFIED |
| Run 1 `make smoke-replay TAGS=keepassxc` | evidence/s3b-smoke-1.log, exit 0 | `ok=25 changed=4 failed=0 skipped=2`; changed: python3-debian (fresh VM), apt_keyring "Install the candidate keyring", "Configure the KeePassXC PPA apt source (deb822)", "Install KeePassXC from the PPA"; skipped (2): apt_keyring "Take the binary keyring as the candidate" (key is ascii) and "Replace the Ubuntu split packages by the PPA keepassxc in one transaction" (no split package on noble) | VERIFIED |
| Run 2 (same) | evidence/s3b-smoke-2.log, exit 0 | `ok=23 changed=0 failed=0 skipped=2`; no fatal/5xx lines (only vagrant-libvirt `[fog][WARNING] Unrecognized arguments: libvirt_ip_command`) | VERIFIED |
| PPA candidate | evidence/s3b-vm-after.txt | Installed/Candidate 2.8.0-1ppa1~noble1 from `ppa.launchpadcontent.net/phoerious/keepassxc/ubuntu noble/main`; CLI `keepassxc-cli 2.8.0`; `/usr/bin/keepassxc` owned by keepassxc; `.sources` Suites noble, Signed-By /etc/apt/keyrings/keepassxc.gpg; key fingerprint D89C 66D0 E31F EA28 74EB D205 6192 2AB6 0068 FCD6 | VERIFIED |
| Rollback (noble) | evidence/s3b-vm-rollback.txt, exit 0 | source + key removed in the VM, `apt-get update`, `apt-get install --allow-downgrades keepassxc=2.7.6+dfsg.1-1build3`: 1 downgraded; Installed/Candidate 2.7.6+dfsg.1-1build3 | VERIFIED (noble); resolute NOT_VERIFIED |
| Final VM state | `vagrant halt` exit 0; `virsh list --all` | `smoke-keepassxc-ppa_default` shut off; `smoke_default` and `smoke-litellm-local_default` shut off, untouched | VERIFIED |

The halted domain `smoke-keepassxc-ppa_default` and its disk remain on the host; removing it is `make smoke-down` (owner approval).

### Laptop read-only snapshot (evidence/s3b-laptop-readonly.txt, 2026-12-03T16:30-04:00)

resolute; keepassxc and keepassxc-full both `ii` 2.7.10+dfsg1-2ubuntu1 (resolute/universe), keepassxc-minimal `un`; no keepassxc source, no keepassxc keyring; `XDG_SESSION_TYPE=wayland`; gnome-shell 50.1-0ubuntu1.5, xdg-desktop-portal 1.21.1+ds-1ubuntu3.1, xdg-desktop-portal-gnome 50.0-0ubuntu1. Same apt state as S3: the transition branch will trigger on the laptop.

### Acceptance criteria after S3b

| ID | Status | Change since S3 |
|---|---|---|
| AC1 | VERIFIED | re-checked 2026-12-03, 2.8.0 still current for resolute and noble |
| AC2 | VERIFIED | rebase changes no role behaviour |
| AC3 | VERIFIED | unchanged role |
| AC4 | VERIFIED | rerun on the rebased tree, all exit 0 |
| AC5 | VERIFIED | fresh VM, run 1 changed=4, run 2 changed=0, PPA candidate 2.8.0-1ppa1~noble1 |
| AC6 | PARTIAL | noble upgrade path re-verified; resolute Ansible transition and Wayland Auto-Type (new, "Laptop apply" step 5) NOT_VERIFIED: laptop only |
| AC7 | VERIFIED noble / NOT_VERIFIED resolute | unchanged |
| AC8 | VERIFIED for apt state | fresh read-only snapshot identical to S3 |
| AC9 | NOT_VERIFIED | review 2 pending (S4) |
| AC-SAFE | PARTIAL: executor-reported | Laptop apt state unchanged (read-only snapshot, VERIFIED). Outside this worktree's files S3b did: `git fetch origin` (updates the shared remote-tracking refs of the repository), created the libvirt domain `smoke-keepassxc-ppa_default` and its disk (halted, left in place), copied logs to `~/.local/share/laptop-bootstrap-agent/2026-11-18-keepassxc-ppa/`. It did not write to the main checkout or other worktrees, did not run `pre-commit install`, did not use the shared stash, did not read secrets (dummy vault file, credentials unset), did not bypass hooks. No main-tree baseline snapshot exists for this mission, so these are not independently verified |

Verdict stays PARTIAL for the same reasons as S3 (resolute transition and Wayland Auto-Type are laptop-only checks; review 2 not run). No blocker found.

### Delegations (S3b)

- Smoke VM sequence (vagrant up --no-provision, shell provision, seed, two replays, post-state, rollback, halt) and log summarising: subagent on Claude Sonnet. Its report was checked against the logs by the executor (recaps, changed tasks, versions). It ran the post-state capture once in parallel with run 2 by mistake, then re-ran it alone after run 2; `s3b-vm-after.txt` is the clean re-run. Run 2 recap is unaffected (changed=0).
- Everything else (rebase, conflicts, PPA re-check, lint, laptop read-only snapshot, docs lookup via context7, report): executor, Claude Opus 5.5.

### Evidence (S3b)

Committed: evidence/s3b-ppa-recheck.txt, s3b-laptop-readonly.txt, s3b-vm-before.txt, s3b-vm-after.txt, s3b-vm-rollback.txt, s3b-range-diff.txt. Gitignored logs (s3b-smoke-up, s3b-provision-shell, s3b-smoke-1, s3b-smoke-2, s3b-halt, s3b-yamllint, s3b-ansible-lint, s3b-syntax, s3b-precommit, s3b-precommit-code, s3b-make-venv-tools) kept in evidence/ and copied to `~/.local/share/laptop-bootstrap-agent/2026-11-18-keepassxc-ppa/`.

### Git state (S3b)

Branch feat/keepassxc-ppa on e5f08b7: ee4efdf (feat), 5ba39fc (docs), then docs commits with this section, the S3b evidence and the resume brief (8ef747e and a follow-up correction commit). No push, no PR, no merge. Remote: `git@github-xgueret:TiPunchLabs/laptop-bootstrap.git` (fetch only).

## Delivery (2026-12-03, owner decisions « go PR go merge et go sauvegarde », relayed by pilotage)

Review 2 (review-2.md): PASS_WITH_RESERVATIONS on Version ee4efdf7702a83e9d2653378570fb4535923696a, no open finding; AC9 VERIFIED by the reviewer; AC6 (resolute transition, Wayland Auto-Type) stays NOT_VERIFIED until the owner apply.

### Database backup (owner-authorized, copy only)

- Located with `ls`/`find` and the path keys of `~/.cache/keepassxc/keepassxc.ini` (`LastActiveDatabase`, `LastOpenedDatabases` = `~/Sync/keepass/vault.kdbx`; `LastKeyFiles` empty: no key file configured, none copied). `LastDatabases` also lists `~/Workspace/share/myKeePassXC.kdbx`, which does not exist. No `.kdbx` was opened, read, decrypted or modified.
- Destination: `~/backups/keepassxc/2026-12-03-pre-2.8/` (dirs 700, files 600), outside every Syncthing folder: the Syncthing config has two folders, `~/Sync/keepass` (id keepass-sync) and `~/Workspace/03-second-brain`; the `path="~"` entry is the `<defaults>` folder template, not a shared folder.
- `cp -p`, then `sha256sum` source vs copy:

| Source | Copy (under the destination) | Size (bytes) | Source mtime | sha256 |
|---|---|---|---|---|
| ~/Sync/keepass/vault.kdbx (active database) | Sync-keepass/vault.kdbx | 59413 | 2026-12-03 16:20:35 | MATCH |
| ~/Sync/keepass/vault.sync-conflict-20260524-195826-QFZNBYY.kdbx | Sync-keepass/ (same name) | 21349 | 2026-01-14 05:06:15 | MATCH |
| ~/backupia/keepassXC/MySafe.kdbx | backupia-keepassXC/MySafe.kdbx | 17669 | 2025-09-13 21:18:13 | MATCH |
| ~/backupia/keepassXC/myKeePassXC.kdbx | backupia-keepassXC/myKeePassXC.kdbx | 18517 | 2025-11-28 17:40:05 | MATCH |
| ~/backupia/keepassXC/myKeepassData.kdbx | backupia-keepassXC/myKeepassData.kdbx | 21157 | 2025-12-12 14:21:53 | MATCH |

- Unsaved changes: not checkable from here. At backup time only `/usr/bin/keepassxc-proxy` (browser integration) was running, no `keepassxc` GUI process was visible. The backup reflects the files on disk at 2026-12-03 ~17:00. The owner should save and close KeePassXC before `make play-keepassxc`; if anything was changed after the backup, copy `vault.kdbx` again first.

### PR and CI

- Branch pushed to `git@github-xgueret:TiPunchLabs/laptop-bootstrap.git` (identity `xgueret` checked with `ssh -T`), head 718a5ee. PR #74 https://github.com/TiPunchLabs/laptop-bootstrap/pull/74 opened against main (e5f08b7).
- CI run 47201903404 (head 718a5ee): `terraform` pass; `lint` FAIL (ansible-lint 26.1.1, ansible-compat 25.12.0): `roles/keepassxc/meta/main.yml:1` `schema[meta]`: `$.galaxy_info.platforms[0].versions[0] 'noble' is not one of ['6.1', '7.1', '7.2', 'all']`, 1 failure. Not merged; BLOCKED signalled to pilotage.
- Root cause (VERIFIED): the `meta.json` schema shipped in the ansible-lint 26.1.1 wheel (PyPI) has no `resolute` in its Ubuntu version enum (`noble`, `questing` present). The local `.venv` copy had been auto-refreshed on 2026-11-16 from ansible-lint `main`, which includes `resolute`, so local lint passed in S3/S3b. jsonschema validation of `roles/keepassxc/meta/main.yml` against the wheel schema: before the fix "not valid under any of the given schemas", after the fix valid. The oneOf error message names another platform's enum, which is misleading.
- Fix (pilot GO 2026-12-03, meta-only): 9a89d2f7703dc9fedd5184e1fae8bfc2e804eacd `fix(keepassxc): drop resolute from role meta platforms`. `roles/keepassxc/meta/main.yml` now lists Ubuntu `noble` only, matching the other roles. No other code change; Galaxy metadata does not gate execution (the role uses `ansible_facts['distribution_release']`), so behaviour on resolute is unchanged. Local after the fix: `.venv/bin/yamllint .` exit 0, `.venv/bin/ansible-lint` exit 0 (evidence/s4-*.log, gitignored).
- Review scope: review 2 covered code commit ee4efdf. The only code change after it is 9a89d2f (role metadata, lint fix), which was not reviewed by Codex.
