# Mission 2026-11-18-keepassxc-ppa — Track upstream KeePassXC through the official PPA

## Objective

Owner request (2026-11-18, pasted to the pilot, adapted by the pilot to the agent workflow):
add the official KeePassXC PPA (`ppa:phoppy/keepassxc`) as an apt source managed by this
playbook, so that `keepassxc` follows upstream releases (2.8.0, released 2026-11-04) through
the normal playbook run instead of the Ubuntu `universe` 2.7.10.

## Initial state (verified by pilotage, 2026-11-18)

- Host series `resolute` (`lsb_release -cs`). Installed: `keepassxc` 2.7.10+dfsg1-2ubuntu1
  (**transitional package**, arch `all`) + `keepassxc-full` 2.7.10+dfsg1-2ubuntu1 (amd64, the
  real binary), both from `resolute/universe`.
- `keepassxc` listed in `roles/bootstrap/vars/main/essentials.yml` (`bootstrap_packages`),
  installed by `Install a list of packages` in `roles/bootstrap/tasks/main.yml:39` (no `state`).
- Third-party repos: `deb822_repository` used in `roles/bootstrap/tasks/install_software.yml`,
  `roles/docker/tasks/install_docker_docker_compose_plugin.yml`, `roles/vagrant/tasks/main.yml`;
  shared `roles/apt_keyring` role.
- **Smoke VM box is `bento/ubuntu-24.04` (noble), not `resolute`** (`test/smoke/Vagrantfile:10`).
- PPA series coverage: **not verified by the pilot** (Launchpad answered 503/403 from here) — Phase 1 item 3.
- Worktree `/home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap-worktrees/keepassxc-ppa`,
  branch `feat/keepassxc-ppa` from `origin/main` `0b892c6`, created by pilotage (no upstream).
  The main checkout (`feat/mise-act-pinact`) and the `portainer` worktree are not touched.

## Roles

| Role     | Who |
| -------- | --- |
| Pilot    | Claude Code `pilotage` (agent-workflow) |
| Executor | separate Claude Code session `exec-keepassxc` in the worktree |
| Reviewer | Codex `review`, routed by the pilot (skip `docs/agent-workflow.md` §5: the executor does not start Codex) |
| Arbiter  | Xavier: plan approval (Phase 2), any action on the real laptop, commit, push, merge |

## Authorizations and limits

- Worktree + smoke VM only (`docs/agent-workflow.md` default; no `smoke-down`).
- **Real laptop: nothing** — no `make play*`, no apt source added, no `apt install/upgrade`, no
  `add-apt-repository`, no `ppa-purge`, nothing under `/etc/apt`. Read-only commands
  (`apt-cache policy`, `lsb_release`, `dpkg -l`) are allowed. Applying the change to the laptop is
  a separate owner action, with the exact command given in `report.md`.
- **No commit, no push** (owner constraint). `report.md` `Version:` = sha256 of
  `git diff --binary 0b892c6` saved as `evidence/change.patch` (+ untracked files listed), and a
  proposed Conventional Commit message.
- Never touch `~/Sync/keepass` or any `.kdbx` file.
- `trash`, never `rm`. Remote operations: none (if one ever becomes necessary, check
  `git remote -v` uses `github-xgueret` first).
- Docs lookups: context7 first, then Launchpad / keepassxc.org.
- Model economy (pilot rule): mechanical work (smoke runs, lint, log parsing) may go to a
  cheaper-model subagent; list delegations in `report.md`.
- Iteration cap: 3 Codex reviews.

## Phase 1 — investigation (read-only, no modification)

1. Read `CLAUDE.md`, `AGENTS.md`, `CONTRIBUTING.md`, `docs/agent-workflow.md`; follow them.
2. Inspect how `roles/apt_keyring` and the roles above declare third-party repos (key download,
   `signed_by`, deb822 fields, `when`/series handling, tags); reuse the same pattern.
3. PPA coverage: which series the PPA publishes `keepassxc` 2.8.x for — at least `resolute`
   (host) and `noble` (smoke VM). **If `resolute` is not published, stop and report** (no silent
   fallback to another series' suite). If only `noble` is missing, state the impact on testing.
4. Package names and transition: the PPA package(s) (`keepassxc` vs `keepassxc-full`, possible
   `Provides/Replaces/Conflicts`), and what apt would do from the current state (transitional
   `keepassxc` 2.7.10 + `keepassxc-full` 2.7.10): simulate with `apt-get -s` on the smoke VM after
   adding the source there, and reason about the host. Say which name the playbook must install.
5. Test setup (`test/smoke`, `Makefile`, lint targets) and how a role/task is verified
   (`docs/agent-workflow.md` verification table).
6. KeePassXC 2.8 database-format note: check the release notes for a KDBX format change and
   what it implies for older clients (e.g. phone apps, other machines reading the synced file).

Deliver `PLAN.md` in this folder (findings with evidence + plan) and stop.

## Phase 2 — plan for the owner's approval (owner decision, nothing modified before it)

`PLAN.md` presents: placement (new role vs task in `bootstrap`, following existing patterns,
tag name); repository definition (deb822, key handling via `apt_keyring` or `signed_by`,
idempotence, series = `ansible_distribution_release`); pinning if Ubuntu and PPA versions
conflict (apt preferences only if needed, with priority); which package name is installed and
what happens to the transitional package; rollback path (remove the source + key,
`apt install keepassxc-full=<ubuntu version> keepassxc=<ubuntu version>` or `ppa-purge`, exact
commands); tests (lint, syntax-check, smoke replay of the tag twice with `changed=0`,
`apt-cache policy` on the VM); the exact command the owner will run on the laptop; a one-line
recommendation to back up the `.kdbx` before the first 2.8 upgrade. The pilot relays a
summary to Xavier and records his decision in the Log below.

## Phase 3 — implementation (after approval only)

- Implement the approved plan; `make lint` (or `.venv/bin/ansible-lint`, `.venv/bin/yamllint .`)
  and `ansible-playbook playbook.yml --syntax-check` clean.
- Smoke VM: replay the touched tag twice, second run `changed=0`; `apt-cache policy keepassxc
  keepassxc-full` on the VM shows the PPA as candidate; record the installed version.
- Laptop: read-only `apt-cache policy` before; no change.
- Docs/BACKLOG updated if the project conventions require it.
- `report.md` with `Verdict:` and `Version:`, then stop; the pilot routes the Codex review.

## Acceptance criteria

| ID  | Criterion | Verification |
| --- | --------- | ------------ |
| AC1 | PPA coverage for `resolute` (and `noble`) established with sources | Phase 1 evidence (context7 / Launchpad URLs, `Release` / `Packages` fetched) |
| AC2 | Owner-approved plan, implementation matches it | `PLAN.md` + Log decision + diff |
| AC3 | Repo declared with the project's existing pattern (deb822, keyring), series not hard-coded | diff review |
| AC4 | Lint and syntax-check pass | command outputs and exit codes |
| AC5 | Smoke: tag replayed twice, second run `changed=0`; PPA is the candidate; installed version recorded | smoke logs, `apt-cache policy` on the VM |
| AC6 | Package transition safe (no removal of KeePassXC, no conflict loop) | `apt-get -s` output on the VM |
| AC7 | Rollback path documented and checked on the VM | commands + output |
| AC8 | Real laptop untouched; exact owner command + `.kdbx` backup recommendation + 2.8 format note in `report.md` | `report.md`, laptop `apt-cache policy` unchanged |
| AC9 | Independent review on the final `Version`, no open blocker | Codex `review-N.md` |

## Deliverables

`PLAN.md` (Phase 1/2), the change in the worktree (uncommitted) + `evidence/change.patch`,
`evidence/` (smoke logs, lint output, apt policy), `report.md` (writing conventions of
`~/.claude/rules/prompt-reports.md`: plain English, evidence-based, VERIFIED / NOT_VERIFIED),
proposed commit message. The pilot delivers the final verdict to Xavier (report also copied to
`/tmp/laptop-bootstrap-keepassxc-ppa.md` and opened).

## Steps

- S1 executor: Phase 1 → `PLAN.md`; stop.
- S2 owner: plan decision (relayed by pilotage).
- S3 executor: Phase 3 → `report.md`; stop.
- S4 Codex review on `Version`; corrections by the same executor; max 3 reviews.
- S5 pilotage: delivery to Xavier (laptop command, commit/push decision).

## Log

- 2026-11-18 (owner brief): mission pasted to pilotage « projet laptop-bootstrap adapter la mission et améliorer le prompt si neccessaire »; adapted: real-laptop actions moved to an owner step, smoke VM is noble (24.04), `keepassxc` is a transitional package for `keepassxc-full`, `Version` = patch sha256 since no commit is allowed.
- 2026-11-18 (owner decision S2, « OK 1 2 3 4 » on PLAN.md §7): (1) use `ppa:phoerious/keepassxc` (the brief's `ppa:phoppy` does not exist); (2) new role `roles/keepassxc`, tag `keepassxc`, installs `keepassxc` and removes `keepassxc-full`/`keepassxc-minimal` in one transaction, `keepassxc` removed from `bootstrap_packages`, Makefile `play-keepassxc` + README tag row; (3) smoke: reuse the existing `smoke_default` VM through the portainer worktree's vagrant state (`VAGRANT_DOTFILE_PATH=/home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap-worktrees/portainer/test/smoke/.vagrant`, run from this worktree's `test/smoke` so this worktree's code is rsynced); no destroy, no undefine, no change to the portainer worktree files; `vagrant halt` at the end to leave it shut off as found; (4) no apt pin. Phase 3 authorized within the mission limits (real laptop: read-only; no commit).
- 2026-11-20 (owner decision UPGRADE-POLICY, review-1 F1): « Accepter latest (Recommandé) ». `state: latest` kept in `roles/keepassxc/tasks/main.yml`; role README gets an Upgrade policy section; report.md updated; F1 resolved. Commit authorized by the pilot for the mission files, no push.
- 2026-12-03 (S3b, owner « go » on plan A via pilotage): rebased onto origin/main e5f08b7 (code commit ee4efdf), Makefile/README conflicts resolved keeping both sides; PPA still 2.8.0; lint/syntax and fresh-VM smoke re-verified; Wayland Auto-Type owner check added to report.md. No push, no PR.
