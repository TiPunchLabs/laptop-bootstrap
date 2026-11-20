# PLAN — keepassxc-ppa (S1: Phase 1 findings + Phase 2 plan)

Status: S1 done, waiting for owner decision (S2). Nothing in the repository other than this file was modified. The laptop was only read (apt-cache policy, dpkg -l/-L, unprivileged apt/dpkg in a scratch directory). No commit.

## 0. Items that need attention first

- D0: the PPA named in the mission does not exist. `ppa:phoppy/keepassxc` returns 404 from the Launchpad API (`https://api.launchpad.net/devel/~phoppy/+archive/ubuntu/keepassxc` -> "Object ... name: '~phoppy'", HTTP 404). The official PPA is `ppa:phoerious/keepassxc` (owner "Launchpad PPA for Janek Bevendorff"), API 200. This plan uses `phoerious`. The owner should confirm this is the PPA intended.
- D1: the straight upgrade is unsafe on the host (resolute). `apt` happily upgrades the transitional `keepassxc` to the PPA 2.8.0 while leaving `keepassxc-full` 2.7.10 installed, but dpkg then keeps the 2.7.10 files (see 3.4). Result: dpkg reports 2.8.0, the binary stays 2.7.10. The playbook must replace `keepassxc-full` explicitly.
- D2: the smoke VM could not be started (stale libvirt domain, see 3.6), so Phase 1 item 4 on the VM is NOT_VERIFIED. The resolute behaviour was simulated on the host instead (unprivileged scratch dirs, no /etc/apt change). The VM is noble anyway and has a different Ubuntu package layout (see 3.3), so it cannot reproduce the resolute transition.
- Minor: upstream 2.8.0 was published 2026-10-21 (GitHub release), PPA build published 2026-10-22; the mission says 2026-11-04.

## 1. Repository patterns (item 1, 2)

Read: CLAUDE.md, AGENTS.md, docs/agent-workflow.md (CONTRIBUTING.md not re-read; CLAUDE.md conventions apply).

- `roles/apt_keyring` (tasks/main.yml): params `apt_keyring_name`, `_path`, `_url`, `_format` (ascii|gpg), optional `_key_id` (narrows the keyring to one key via filter_key_id.yml and asserts it is present). Rebuilt in a tempdir every run, installed only if bytes differ; notifies `Refresh apt cache after keyring rotation`.
- Dedicated roles (docker, vagrant) do: include_role apt_keyring with `apply: tags`, then `ansible.builtin.deb822_repository` with `signed_by`, `notify: Update apt cache`, `meta: flush_handlers`, then the apt install. vagrant already uses `suites: "{{ ansible_facts['distribution_release'] }}"` (roles/vagrant/vars/main.yml:8) -> same approach for the PPA.
- Pattern A (`bootstrap_software_list`, roles/bootstrap/vars/main/software.yml): untagged, one batched install at the end, no hook to remove another package, suites are literal strings. Does not fit (see 4.1).
- `keepassxc` is listed in `roles/bootstrap/vars/main/essentials.yml:9`, installed by `Install a list of packages` (roles/bootstrap/tasks/main.yml, untagged).
- No reference to keepassxc anywhere else in the repo (grep).

## 2. PPA coverage (item 3, AC1) — VERIFIED

| Series | Evidence | Result |
|---|---|---|
| resolute (host) | `https://ppa.launchpadcontent.net/phoerious/keepassxc/ubuntu/dists/resolute/InRelease` HTTP 200 (Origin LP-PPA-phoerious-keepassxc, Version 26.04, Date 2026-10-22); API getPublishedSources: `2.8.0-1ppa1~resolute1`, Published 2026-10-22, component main | published |
| noble (smoke VM) | `.../dists/noble/InRelease` HTTP 200; API: `2.8.0-1ppa1~noble1`, Published 2026-10-22 | published |

Also 200 for questing and plucky. Architectures in the resolute Release: amd64 amd64v3 arm64 armhf i386 ppc64el riscv64 s390x. The stop condition (resolute missing) does not apply.

Note: from this shell, `https://ppa.launchpadcontent.net/phoppy/...` and `launchpad.net/~phoppy` never resolved; an earlier 503/403 seen by the pilot was this wrong owner name plus transient errors.

Signing key: fingerprint `D89C66D0E31FEA2874EBD20561922AB60068FCD6` (key id `61922AB60068FCD6`), uid "Launchpad PPA for Janek Bevendorff", 4096 bit. Launchpad API `signing_key_fingerprint` and the key fetched from `https://keyserver.ubuntu.com/pks/lookup?op=get&options=mr&search=0xD89C66D0E31FEA2874EBD20561922AB60068FCD6` agree.

## 3. Package names and transition (item 4, AC6)

### 3.1 What the PPA ships (Packages file, amd64)

Only one binary package: `keepassxc` (the real binary, 2.8.0-1ppa1~<series>1), `Replaces: keepassxc-beta`, `Conflicts: keepassxc-beta`. No `keepassxc-full`, no Provides/Replaces/Conflicts toward `keepassxc-full` or `keepassxc-minimal`. resolute build depends on Qt6 libs (libqt6* >= 6.10.2, libbotan-3-10); noble build on libbotan-2-19 and Qt6.

### 3.2 Ubuntu resolute (host)

- `keepassxc` 2.7.10+dfsg1-2ubuntu1: arch all, transitional, `Depends: keepassxc-full | keepassxc-minimal`, owns no binary.
- `keepassxc-full` 2.7.10+dfsg1-2ubuntu1: the real binary (/usr/bin/keepassxc, -cli, -proxy, .desktop, icons, translations), `Replaces: keepassxc`, `Provides: keepassxc (= ...)`, `Conflicts: keepassxc-minimal`, `Breaks: keepassxc (<< 2.7.7+dfsg.1-3~)`.
- `keepassxc-minimal` exists with the same file layout.
- Both installed now, both from resolute/universe (apt-cache policy, dpkg -l).

### 3.3 Ubuntu noble (smoke VM)

Archive has `keepassxc` 2.7.6+dfsg.1-1build3 (universe), a real package, no transitional/full split (Launchpad API). The VM therefore tests a different transition (2.7.6 real -> 2.8.0 real, plain upgrade) and cannot show the resolute problem.

### 3.4 Simulation on the host (scratch dirs, nothing under /etc/apt; sources.list in scratchpad with resolute + updates + security + PPA)

`apt-cache policy` with the PPA: keepassxc candidate `2.8.0-1ppa1~resolute1` (500, PPA), installed 2.7.10; keepassxc-full candidate stays 2.7.10 (PPA has none).

| Command (`apt-get -s`) | Result |
|---|---|
| `install keepassxc` (current playbook behaviour) | 1 upgraded (keepassxc -> PPA 2.8.0), 1 new (qt6-image-formats-plugins), 0 removed. keepassxc-full stays. |
| `install keepassxc keepassxc-full-` | REMOVE keepassxc-full, upgrade keepassxc, +qt6-image-formats-plugins. Clean, no conflict. |
| `remove keepassxc-full` alone | pulls in `keepassxc-minimal` (transitional dep) -> not a usable intermediate step. |
| `remove keepassxc keepassxc-full` | both removed, nothing else. |
| `upgrade` after adding the PPA | would upgrade keepassxc (and only that) -> the problem below also hits a plain `apt upgrade`. |

apt -s does not unpack files. Unprivileged dpkg run in a scratch root (`dpkg --root=<scratch> --force-not-root --force-depends --no-triggers --force-script-chrootless`): install Ubuntu keepassxc-full 2.7.10, then `--unpack` the PPA `keepassxc_2.8.0-1ppa1~resolute1_amd64.deb`:

- output: "Replaced by files in installed package keepassxc-full (2.7.10+dfsg1-2ubuntu1) ..."
- `/usr/bin/keepassxc` sha256 after = `d0861546cd82370c...` = the keepassxc-full file; the PPA file is `e8ec8591d4baf040...`; `dpkg -S /usr/bin/keepassxc` -> `keepassxc-full`.
- The two packages overlap on `/usr/bin/keepassxc{,-cli,-proxy}`, the .desktop file, icons, docs, translations (dpkg-deb -c vs dpkg -L).
- Cause: `keepassxc-full` carries an unversioned `Replaces: keepassxc`, so dpkg lets it win over the new `keepassxc` files.

Conclusion (VERIFIED in scratch root, not on the real system): without removing `keepassxc-full`, the host would end with package keepassxc 2.8.0 but the 2.7.10 binary, silently. Removing `keepassxc-full` must happen in the same apt transaction as the install of PPA `keepassxc` (removing it alone drags in keepassxc-minimal, which has the same Replaces problem; I did not unpack-test minimal, it is an inference from its metadata).

Which name the playbook installs: `keepassxc` (the only package the PPA ships). Pin it to nothing, drop `keepassxc-full` / `keepassxc-minimal`.

Pinning: not needed today. Same priority 500, PPA version is higher: `2.8.0-1ppa1~resolute1` > `2.7.10+dfsg1-2ubuntu1`. Watch item: a future Ubuntu `2.8.0+dfsg-1` compares greater than the PPA build (`dpkg --compare-versions` -> true), so apt would then flip back to Ubuntu's `keepassxc` (transitional on resolute) pulling `keepassxc-full`. Acceptable (same upstream version); a pin is only needed if the owner wants the PPA forced.

### 3.5 Other effects seen

- Upgrade adds `qt6-image-formats-plugins`; removing keepassxc-full makes qt5 libs (libqt5concurrent5t64, libzxcvbn0) autoremovable; the playbook does not run autoremove.
- No other installed package depends on keepassxc (rdepends --installed).
- User state dirs exist: `~/.config/keepassxc`, `~/.cache/keepassxc` (not touched). 2.8 moves app state to XDG_STATE_HOME (`~/.local/state/keepassxc`, absent today); package removal does not delete user data.

### 3.6 Smoke VM (item 4, VM part) — NOT_VERIFIED

`make smoke-status` -> "default not created (libvirt)". Delegated to a haiku subagent: `make smoke-up` exit 2, log: `Name 'smoke_default' of domain about to create is already taken`. A stale libvirt domain `smoke_default` exists outside vagrant's state. Not touched (removal = virsh undefine / vagrant destroy, needs owner approval; `smoke-down` is not allowed). Logs: `<scratchpad>/vm/smoke-up.log`, `smoke-status*.txt`.

## 4. Test setup (item 5)

- `make lint` (pre-commit hooks), `make lint-ansible`, `.venv/bin/yamllint .`, `.venv/bin/ansible-playbook playbook.yml --syntax-check`, all with the dummy vault file (agent-workflow §4.1).
- Smoke: `make smoke-up`, `make smoke-replay TAGS=<tag>` twice (second `changed=0`). Box `bento/ubuntu-24.04` (noble), vagrant tag skipped. Verification table row "Role, vars, playbook" applies.
- Smoke replay with `TAGS=keepassxc` on noble covers the key, the source, the install and idempotence; it does not cover the keepassxc-full removal branch (not present on noble). That branch is covered by the host scratch simulation (3.4) and by a laptop run.

## 5. KeePassXC 2.8 database format note (item 6)

Source: GitHub release `2.8.0` (published 2026-10-21) body, CHANGELOG.md (develop), context7 docs (/keepassxreboot/keepassxc).

- No KDBX format change is listed in 2.8.0. The last format change in the changelog is "Implement KDBX 4.1 [#7114]" (2.7.0 era). Apps that read KDBX 4.1 today keep reading.
- "Linux: Add Quick Unlock using Polkit (adds a UUID to public metadata, marking database as modified on first launch)": the first open with 2.8 writes the database file once. In a synced folder (Syncthing) that is a modification propagated to other devices; conflict risk if another device edits at the same time. Older clients should ignore the extra public metadata (NOT_VERIFIED for each client; stated only by upstream wording).
- Other 2.8 changes that touch the user: Qt 6 migration, app state moved to XDG_STATE_HOME, Clone Entry shortcut now Ctrl+D, Wayland Auto-Type portal support (relevant: the owner runs Wayland).
- Recommendation: back up the `.kdbx` (copy outside the sync folder) before the first 2.8 launch. I did not touch any .kdbx.

## 6. Phase 2 — proposal for owner approval

### 6.1 Placement
New role `roles/keepassxc` (template: roles/vagrant + roles/docker), included from `roles/bootstrap/tasks/main.yml` with tag `keepassxc` on the task and under `apply: tags:`. Remove `keepassxc` from `bootstrap_packages` (essentials.yml:9) so the untagged package task does not manage it; the role owns it. Add `play-keepassxc` target pair in the Makefile and a README "Available Tags" row. Order: place the include before the tagged roles that follow; the role must also run on an untagged full run (include_role without extra gating).
Alternative (not recommended): Pattern A entry. Rejected: no tag, no removal hook, literal suites.

### 6.2 Tasks
1. Assert os_family Debian / `ansible_facts['distribution'] == 'Ubuntu'` (PPA only valid on Ubuntu).
2. `apt_keyring` include: name `keepassxc`, path `/etc/apt/keyrings/keepassxc.gpg`, url `https://keyserver.ubuntu.com/pks/lookup?op=get&options=mr&search=0xD89C66D0E31FEA2874EBD20561922AB60068FCD6`, format `ascii`, key_id `D89C66D0E31FEA2874EBD20561922AB60068FCD6` (fingerprint, stricter than the short id; filter_key_id's `gpg --export` accepts it).
3. `deb822_repository`: name `keepassxc` -> `/etc/apt/sources.list.d/keepassxc.sources`, types deb, uris `https://ppa.launchpadcontent.net/phoerious/keepassxc/ubuntu`, suites `{{ ansible_facts['distribution_release'] }}`, components `main`, signed_by the keyring, `notify: Update apt cache`; flush handlers. Ensure `python3-debian` as vagrant/docker do.
4. Probe `dpkg-query -W -f='${db:Status-Status}' keepassxc-full keepassxc-minimal` (`changed_when: false`, `failed_when: false`).
5. One apt transaction when a Ubuntu split package is installed: `apt-get install -y keepassxc keepassxc-full- keepassxc-minimal-` through `ansible.builtin.command` (the apt module has no "pkg-" syntax; to be confirmed at implementation, otherwise remove both packages then install in two tasks, with the keepassxc-minimal caveat above), guarded by the probe so a second run is a no-op.
6. `ansible.builtin.apt: name keepassxc state: present` (superseded at implementation: `state: latest`, owner decision 2026-11-20, see report.md) (PPA is the candidate; no `latest`, so playbook runs do not surprise-upgrade beyond the normal `update` tag behaviour).
7. No pinning file. Document the version-compare watch item in the role README / BACKLOG.

Idempotence: key and source are idempotent by construction; the transition command runs only when keepassxc-full/minimal is present; second run `changed=0`.

### 6.3 Rollback (to document, check on the VM where possible)
```bash
sudo rm /etc/apt/sources.list.d/keepassxc.sources /etc/apt/keyrings/keepassxc.gpg
sudo apt-get update
# resolute: restore Ubuntu split packages in one transaction
sudo apt-get install --allow-downgrades keepassxc-full=2.7.10+dfsg1-2ubuntu1 keepassxc=2.7.10+dfsg1-2ubuntu1
# noble: sudo apt-get install --allow-downgrades keepassxc=2.7.6+dfsg.1-1build3
```
Alternative: `ppa-purge` (not installed here, not required). Do not rename the source file before checking the role did not also keep keepassxc in `bootstrap_packages`. Warning: a database already saved by 2.8 may carry the new public metadata; 2.7 is expected to open it (NOT_VERIFIED), back up first.

### 6.4 Tests (Phase 3)
- Lint, yamllint, syntax-check with the dummy vault file.
- Smoke replay `TAGS=keepassxc` twice, second `changed=0`; `apt-cache policy keepassxc` on the VM shows the PPA as candidate/installed (noble: 2.8.0-1ppa1~noble1); record `keepassxc-cli --version`.
- Rollback on the VM (noble variant). The resolute-specific branch is validated only by the host scratch simulation; say so in the report.
- Prerequisite: the stale libvirt domain `smoke_default` must be cleared by the owner (or the owner authorizes the exact command).

### 6.5 Laptop command for the owner (after review/merge, not run by agents)
Before: `apt-cache policy keepassxc keepassxc-full` (read-only), back up the `.kdbx` outside the sync folder.
Then: `make play TAGS=keepassxc` (the role enables the source and performs the transition). Check mode first: `make play-check`-style run is a preview only; the transition command is not check-mode safe (command module). Exact target to be confirmed in report.md.

## 7. Decisions needed from the owner

1. Confirm the PPA is `ppa:phoerious/keepassxc` (the `phoppy` name does not exist).
2. Approve the new role `keepassxc` with explicit replacement of `keepassxc-full` (required by D1) and removal of `keepassxc` from `bootstrap_packages`.
3. Smoke VM: authorize cleaning the stale `smoke_default` libvirt domain (e.g. `virsh -c qemu:///system list --all` to inspect, then `virsh -c qemu:///system undefine smoke_default --remove-all-storage` or `vagrant destroy`), or accept that Phase 3 smoke evidence is delayed. Alternative: run the smoke on a differently named VM.
4. Pinning: accept no pin now (watch item in 3.4), or require a pin.

## 8. Delegations and evidence

- Delegated (haiku subagent): `make smoke-status`, `make smoke-up` (failed, see 3.6). No other delegation.
- Scratch evidence (not in repo): `/tmp/claude-1000/-home-xgueret-Workspace-02-infrastructure-local-laptop-bootstrap-worktrees-keepassxc-ppa/46894375-94b7-40d6-bad3-0e0d692a07ca/scratchpad/` (`apt/sources.list`, `ppa/` debs and scratch dpkg root, `vm/` logs).
- Laptop impact: none (no write under /etc/apt, no install, no kdbx access). Two downloaded .deb files and the scratch root are in the scratchpad and can be trashed.
