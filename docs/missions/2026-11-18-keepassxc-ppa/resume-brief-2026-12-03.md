# Resume brief — 2026-11-18-keepassxc-ppa, step S3b (2026-12-03)

Pilot: pilotage (agent-workflow). Owner approval « go » on plan A, 2026-12-03: bring the branch up to
date, re-verify, then Codex review 2. Not authorized: push, PR, merge, any change on the real
laptop (apt, sources, keyrings, KeePassXC config, `.kdbx` files).

## Why now

The owner switched the laptop to a GNOME Wayland session (GNOME Shell 50.1,
xdg-desktop-portal-gnome 50.0). KeePassXC 2.7.10 (Ubuntu `keepassxc-full`) has no Wayland
Auto-Type: global Ctrl+Shift+V does nothing. The KeePassXC user guide documents Wayland Auto-Type
through the Remote Desktop and Global Shortcuts portals, GNOME supported since 48. The PPA 2.8
line is therefore the actual fix for the owner.

## Inputs

- `mission.md`, `PLAN.md`, `report.md` (Version 511a8fe, PARTIAL), `review-1.md` (F1 resolved by
  owner decision UPGRADE-POLICY 2026-11-20; F2, F3 handled in C1), `evidence/`.
- Branch `feat/keepassxc-ppa` (7f23e28), 40 commits behind `origin/main`, never pushed.
  `git merge-tree` shows conflicts in `Makefile` and `README.md`.

## Do

1. In this worktree only: `git fetch`, rebase `feat/keepassxc-ppa` onto `origin/main` (the branch
   was never pushed). Resolve `Makefile` / `README.md` keeping both sides (new targets and docs
   from main plus `play-keepassxc` and the KeePassXC docs). Do not touch the main checkout (behind,
   untracked files of another mission) nor other worktrees.
2. Re-check the PPA: current version published for resolute and noble (it may be newer than
   2.8.0); update the report's expected version and the owner command if needed.
3. Re-run the §4.2 checks of `docs/agent-workflow.md` (ansible-lint, yamllint, syntax-check) and the
   smoke VM: `TAGS=keepassxc` twice (second run `changed=0`), PPA is the candidate, rollback path.
   Keep raw outputs in `evidence/`.
4. Add to `report.md` a section "S3b (2026-12-03)": rebase base and result, conflict resolutions,
   checks, new `Version:` = code commit after rebase, and the Wayland Auto-Type acceptance check
   below in the owner apply section.
5. Wayland Auto-Type (new part of AC6, owner-side only): in "Laptop apply", after the install
   checks, add the steps: KeePassXC Settings → Auto-Type shows the portal backend; first
   Ctrl+Shift+V asks for the GNOME remote desktop permission; the global shortcut is configured
   through GNOME Settings → Apps → KeePassXC if needed; Auto-Type types into a test field.
   Mark it NOT_VERIFIED in the report (laptop-only); cite the KeePassXC user guide "Wayland Support".
   Also note the Wayland limits (no window-title matching, selection dialog every time).
6. Conventional commits on the branch. Stop: no push, no PR.

## Limits

- Scope = rebase + re-verification + report. No role behaviour change unless the rebase forces
  one; if it does, describe it as a finding.
- Smoke VM and scratch apt only; nothing under the real `/etc/apt`, no sudo on the laptop.
- Model economy: delegate mechanical runs and log parsing to a cheaper subagent (Sonnet/Haiku);
  list each delegation and your own model in the report.

## Signal

`hc send t2 "REPORT READY laptop-bootstrap/2026-11-18-keepassxc-ppa S3b <code sha>"` or
`hc send t2 "BLOCKED laptop-bootstrap/2026-11-18-keepassxc-ppa S3b: <reason>"`.
