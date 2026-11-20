# Report — 2026-11-18-keepassxc-ppa (S3)

Verdict: PARTIAL
Version: 511a8fef085d428acc214636e91cea281f01b32c (code commit on feat/keepassxc-ppa; `git diff 0b892c6..511a8fef085d428acc214636e91cea281f01b32c`)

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
