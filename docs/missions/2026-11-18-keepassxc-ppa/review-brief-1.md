# Review brief 1 — 2026-11-18-keepassxc-ppa

Reviewer: Codex, independent. Common rules: /home/xgueret/Workspace/01-projets/tipunchlabs/agent-workflow/AGENTS.md. Review 1 of at most 3.

## Inputs

- Worktree: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap-worktrees/keepassxc-ppa, branch `feat/keepassxc-ppa` from `0b892c6`. Nothing is committed (owner constraint).
- Version under review: `6a3d383cbe73cb61b7f123fb05931947dad349ae01c73b5f2a72c7ec34a483a7` = sha256 of `docs/missions/2026-11-18-keepassxc-ppa/evidence/change.patch`. First check that `git diff --binary 0b892c6 | sha256sum` gives the same value; if not, say so and review the working tree as found.
- Contract: `docs/missions/2026-11-18-keepassxc-ppa/mission.md` (AC1–AC9, limits, Log with the owner decision « OK 1 2 3 4 »), `PLAN.md` (approved plan, §6–7), `report.md` (PARTIAL), `evidence/`.
- Project rules: `CLAUDE.md`, `AGENTS.md`, `CONTRIBUTING.md`, `docs/agent-workflow.md` of the worktree.

## What to check

1. Implementation matches the approved plan: PPA `ppa:phoerious/keepassxc`, new role `roles/keepassxc` (tag `keepassxc`), `keepassxc` removed from `bootstrap_packages`, Makefile `play-keepassxc`, README tag row, no pin. Same pattern as `roles/vagrant` / `roles/docker` (`apt_keyring`, `deb822_repository`, `signed_by`, series from `ansible_facts['distribution_release']`, tags on include and `apply`).
2. The transition task (`apt-get install -y keepassxc keepassxc-full- keepassxc-minimal-` behind a `dpkg-query` probe): correctness on resolute (host has `ii keepassxc-full`), idempotence (second run `changed=0` on a machine that already transitioned), `changed_when`/`failed_when`, `--check` behaviour, the `noqa` justifications.
3. The declared deviation: `state: latest` instead of `present`. Is it consistent with the mission objective (follow upstream through the normal playbook run)? Risks (unattended upgrades on every full run). Grade it; the owner decides if it stays.
4. Evidence: lint/yamllint/syntax-check/pre-commit logs; smoke logs (run 1 changed=3, run 2 changed=0), `vm-after.txt` (PPA installed and candidate), `vm-rollback.txt`, `host-sim-transition.txt`. Do they prove what the report claims? Is AC6 PARTIAL stated honestly?
5. Owner laptop instructions in `report.md`: exact, safe, ordered (`.kdbx` backup first, verify `dpkg -S /usr/bin/keepassxc`), rollback commands correct for resolute.
6. Limits: nothing on the real laptop beyond read-only commands; no `.kdbx` or `~/Sync/keepass` access; no commit; portainer worktree files not edited.

You may re-run `.venv/bin/yamllint .`, `.venv/bin/ansible-lint`, `.venv/bin/ansible-playbook playbook.yml --syntax-check` (use a dummy vault password file as the executor did; never read the real vault). Do not start the smoke VM, do not run anything with `sudo`, no network needed.

## Output

Write only `docs/missions/2026-11-18-keepassxc-ppa/review-1.md`: `VERDICT: PASS | PASS_WITH_RESERVATIONS | CHANGES_REQUESTED`, `Version: 6a3d383cbe73cb61b7f123fb05931947dad349ae01c73b5f2a72c7ec34a483a7`, findings `F<k> [blocker|major|minor] file:line — problem — expected fix`, AC table (AC1–AC9 → proof → VERIFIED / NOT_VERIFIED / FAIL), commands with exit codes, what you did not check. Write nothing else; no commit.
