# Review brief 2 — 2026-11-18-keepassxc-ppa

Reviewer: Codex, independent. Common rules: /home/xgueret/Workspace/01-projets/tipunchlabs/agent-workflow/AGENTS.md. Review 2 of at most 3.

## Inputs (read only these)

- Worktree: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap-worktrees/keepassxc-ppa, branch `feat/keepassxc-ppa`, rebased onto `origin/main` e5f08b7.
- Version under review: `ee4efdf7702a83e9d2653378570fb4535923696a` (code commit). Diff: `git diff e5f08b7..ee4efdf`. Later commits on the branch are docs/evidence only; check that with `git diff --stat ee4efdf..HEAD`.
- Contract: `docs/missions/2026-11-18-keepassxc-ppa/mission.md` (AC1–AC9; AC6 now also includes an owner-side Wayland Auto-Type check), `report.md` — read the "S3b (2026-12-03)" section, "Laptop apply", "Rollback", "C2" — and `review-1.md` (your previous findings).
- Owner decisions: UPGRADE-POLICY 2026-11-20 « accept latest » (resolves review-1 F1: do not re-raise `state: latest` as a defect); « go » plan A 2026-12-03 (`resume-brief-2026-12-03.md`).

## What to check

1. Review-1 F2 (rollback instructions) and F3 (AC8 evidence qualification) are fixed in the report and `roles/keepassxc/README.md`.
2. Rebase correctness: `Makefile` and `README.md` conflict resolutions keep main's content (portainer, litellm) and add keepassxc; `roles/` unchanged versus 511a8fe (`evidence/s3b-range-diff.txt`, or `git range-diff`).
3. Role behaviour on resolute (laptop has `ii keepassxc-full`): transition task, probe `when:`, `changed_when`/`failed_when`, idempotence.
4. S3b evidence supports the claims (smoke run 1/2, vm-after, rollback, PPA re-check, laptop read-only snapshot). AC6 PARTIAL is stated honestly; the Wayland Auto-Type owner steps in "Laptop apply" are accurate and safe (`.kdbx` backup first).
5. Limits: nothing on the real laptop beyond read-only commands; no push.

You may re-run `.venv/bin/yamllint .`, `.venv/bin/ansible-lint`, `.venv/bin/ansible-playbook playbook.yml --syntax-check` (dummy vault password file, never the real vault). No smoke VM, no sudo, no network.

## Output

Write only `docs/missions/2026-11-18-keepassxc-ppa/review-2.md`: `VERDICT: PASS | PASS_WITH_RESERVATIONS | CHANGES_REQUESTED`, `Version: ee4efdf7702a83e9d2653378570fb4535923696a`, findings `F<k> [blocker|major|minor] file:line — problem — expected fix`, AC table (AC1–AC9 → proof → VERIFIED / NOT_VERIFIED / FAIL), commands with exit codes, what you did not check. No commit.

When `review-2.md` is final, signal the pilot with this single plain command:
`/home/xgueret/.local/libexec/agent-workflow/aw-review-signal laptop-bootstrap/2026-11-18-keepassxc-ppa review-2.md <VERDICT>`.
