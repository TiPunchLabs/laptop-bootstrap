# Review brief 1 — laptop-bootstrap/2026-12-08-litellm-bare-gateway (Codex)

Rules: /home/xgueret/Workspace/01-projets/tipunchlabs/agent-workflow/AGENTS.md and /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/CLAUDE.md hard rules. Read only; write only the output file.

SECRET HYGIENE (owner brief §3, applies to you): never run `pass`, `ansible-vault`, `make vault-*`, `bin/ansible-vault-pass.sh`, any `make` target or ansible/ansible-lint command (they can call the vault script), `docker`, `env`/`printenv`. Never open `group_vars/all/vault/*`. Never quote IP addresses, host names, or key material in your review. Reading the diff, the role, scripts, tests and mission evidence files is enough.

- Contract: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/mission.md (incl. Addendum 1) and owner brief /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/owner-brief.md (French). Report (French): /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/report.md. Evidence: ~/.local/share/laptop-bootstrap-agent/2026-12-08-litellm-bare-gateway/ (filtered outputs).
- Version: PR #77 head 487f9af059e241a72d5fd9c51b61b3e6a340aa64 (worktree /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway). Diff: `git diff e5ddb31...487f9af059e241a72d5fd9c51b61b3e6a340aa64` (content commits 0482493 provisioning, 3c12c20 version bump).

## Check (lean)

1. bin/litellm-check.sh + Makefile target: obtains the master key without ever printing it (no xtrace, no echo, no curl -v, no body/header output, no argv exposure in process list if avoidable — judge), prints only statuses/booleans/counts; fails closed. This is the most important item: it will run on the real laptop.
2. Role: provider env and model catalogue removed; startup secrets only; `store_model_in_db: true` and its v1.109.1/v1.112.3 source citation; `comparisons: env: strict` effect; new volume `litellm_pgdata_v2` with old volume never removed/pruned; preflights (shared volume, Postgres major) still protect; DOCKER-USER filter and bind scope unchanged; no purge/reset/rotation mechanism.
3. Version bump 3c12c20 (v1.112.3): pinned by digest, consistent with tasks' image check; risk statement in report §6 accurate.
4. Docs: README covers provision, status check, initial rebuild vs redeploy, rollback, Terraform hand-off; behaviour changes noted.
5. Owner sequence §8 safe for the owner's uncommitted work (vault change + 1-line change), and the rollback procedure sound.
6. Report honesty: VM vs laptop columns, incident §7 (vault script triggered once, gpg failed) described accurately.

## Output

/home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/review-1.md, English: line 1 `VERDICT: PASS | PASS_WITH_RESERVATIONS | CHANGES_REQUESTED`, line 2 `Version: 487f9af059e241a72d5fd9c51b61b3e6a340aa64`, findings `F<k> [blocker|major|minor] file:line — problem — expected fix`, AC1-AC7 + AC-SAFE table, commands run.

When done: hc send t2 "REVIEW READY laptop-bootstrap/2026-12-08-litellm-bare-gateway review-1.md VERDICT=<v>"
