# Review brief 2 — laptop-bootstrap/2026-12-08-litellm-bare-gateway (Codex, delta)

Rules: /home/xgueret/Workspace/01-projets/tipunchlabs/agent-workflow/AGENTS.md and /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/CLAUDE.md hard rules. Read only; write only the output file.

SECRET HYGIENE (unchanged from brief 1): never run `pass`, `ansible-vault`, `make vault-*`, `bin/ansible-vault-pass.sh`, any `make` target or ansible/ansible-lint command, `docker`, `env`/`printenv`; never open `group_vars/all/vault/*`; never quote IPs, host names or key material. You MAY run `bash test/litellm/run-check-tests.sh` (doubles + synthetic key only) if it calls none of the forbidden commands — read it first.

- Contract: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/mission.md, owner brief /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/owner-brief.md. Previous review: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/review-1.md. Correction brief: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/correction-brief-1.md. Report §9 + §4: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/report.md. Evidence: ~/.local/share/laptop-bootstrap-agent/2026-12-08-litellm-bare-gateway/.
- Version: PR #77 head 42b748927fb9f11d50f75a3b318a5bbcb0b60d9a. Delta: `git diff 487f9af059e241a72d5fd9c51b61b3e6a340aa64..42b748927fb9f11d50f75a3b318a5bbcb0b60d9a`.
- Owner decision D-LITELLM-VERSION = A (keep v1.112.3, commit 3c12c20).

## Check (delta)

1. F1 closed: xtrace disabled before any secret handling in every path; tests really exercise bash -x / SHELLOPTS / BASH_XTRACEFD with a synthetic key and a positive control.
2. F2 closed: every inspection/parse failure fails closed; INCOMPLETE never reported as PASS; tests per path.
3. F3 closed: rollback procedure's validation exists after the revert; rehearsal evidence matches the literal procedure.
4. f68c8ed (store_model_in_db read inside the container shell): no secret exposure, correct.
5. No regression; report honest.

## Output

/home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/review-2.md, English: line 1 `VERDICT: PASS | PASS_WITH_RESERVATIONS | CHANGES_REQUESTED`, line 2 `Version: 42b748927fb9f11d50f75a3b318a5bbcb0b60d9a`, findings `F<k> [blocker|major|minor] file:line — problem — expected fix`, AC table, commands run.

When done: hc send t2 "REVIEW READY laptop-bootstrap/2026-12-08-litellm-bare-gateway review-2.md VERDICT=<v>"
