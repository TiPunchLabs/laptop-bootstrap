# Review brief 1 — laptop-bootstrap/2026-12-08-litellm-admin-user (Codex)

Rules: /home/xgueret/Workspace/01-projets/tipunchlabs/agent-workflow/AGENTS.md. Read only; write only the output file.

- Contract: mission.md in this folder (AC1-AC4). Report: report.md in this folder. Project rules: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap-worktrees/litellm-admin-invite/CLAUDE.md.
- Version: PR #79 head a03b04e8f2f871564ae02b7b6af0c79d628ca89a (worktree /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap-worktrees/litellm-admin-invite). Diff: `git diff 4eda989...a03b04e8f2f871564ae02b7b6af0c79d628ca89a`.
- Pilot ruling D-INVITE-KEY = A (transient owner-owned key, budget 0, 10 min, deleted).

## Check (lean, docs PR)

1. roles/litellm/README.md "Admin UI login": the blank-database invitation procedure is correct for LiteLLM v1.112.3 (cross-check the claims against the report's code references), ordered, safe: master key and key values never printed (no echo, no set -x, no process-list exposure beyond what the report states), temporary key deleted and expiry bounded, role check proxy_admin, final state check with bin/litellm-check.sh.
2. Note in the report: `models: []` means all models; verify the README safeguards are adequate and stated.
3. No owner e-mail or other personal/secret value in versioned files (grep for @ and tokens).
4. Report honest about AC2 pending owner and the hygiene incident (vault script triggered by ansible-lint hook, nothing decrypted).

Do not call the LiteLLM API, do not run make/ansible, do not read the vault. Do not open images.

## Output

review-1.md in this folder, English: line 1 `VERDICT: PASS | PASS_WITH_RESERVATIONS | CHANGES_REQUESTED`, line 2 `Version: a03b04e8f2f871564ae02b7b6af0c79d628ca89a`, findings `F<k> [blocker|major|minor] file:line — problem — expected fix`, AC table, commands run.

When done: hc send t2 "REVIEW READY laptop-bootstrap/2026-12-08-litellm-admin-user review-1.md VERDICT=<v>"
