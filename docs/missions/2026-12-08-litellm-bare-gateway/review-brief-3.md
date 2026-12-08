# Review brief 3 — laptop-bootstrap/2026-12-08-litellm-bare-gateway (Codex, delta)

Rules: /home/xgueret/Workspace/01-projets/tipunchlabs/agent-workflow/AGENTS.md and /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/CLAUDE.md hard rules. Read only; write only the output file.

SECRET HYGIENE (unchanged from brief 1): never run `pass`, `ansible-vault`, `make vault-*`, `bin/ansible-vault-pass.sh`, any `make` target or ansible/ansible-lint command, `docker`, `env`/`printenv`; never open `group_vars/all/vault/*`; never quote IPs, host names or key material. You MAY run `bash test/litellm/run-check-tests.sh` (doubles + synthetic key only) if it calls none of the forbidden commands — read it first.

- Contract: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/mission.md, owner brief /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/owner-brief.md. Previous reviews: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/review-1.md, /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/review-2.md. Correction brief: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/correction-brief-2.md. Report §10 + §4: /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/report.md. Evidence: ~/.local/share/laptop-bootstrap-agent/2026-12-08-litellm-bare-gateway/ (checks-cycle2/).
- Version: PR #77 head 2063dc6be4d24548f5dd95b417707bc41004c724. Delta: `git diff 42b748927fb9f11d50f75a3b318a5bbcb0b60d9a..2063dc6be4d24548f5dd95b417707bc41004c724`.
- Owner decision D-LITELLM-VERSION = A (keep v1.112.3, commit 3c12c20).

## Check (delta, final cycle — cap 3)

1. Review-2 F2 closed: curl exit status preserved, transfer failure fails regardless of captured status/body; non-list catalogue fields are schema errors, never count 0; tests per route.
2. Review-2 F3 closed: README rollback = exactly the rehearsed separate-worktree procedure, then main-checkout update; never operates in the owner's dirty main checkout; report §4 identical; rehearsal evidence matches the literal published commands.
3. No regression from 28f4efb (F1 still closed); report honest.

## Output

/home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/review-3.md, English: line 1 `VERDICT: PASS | PASS_WITH_RESERVATIONS | CHANGES_REQUESTED`, line 2 `Version: 2063dc6be4d24548f5dd95b417707bc41004c724`, findings `F<k> [blocker|major|minor] file:line — problem — expected fix`, AC table, commands run.

When done: hc send t2 "REVIEW READY laptop-bootstrap/2026-12-08-litellm-bare-gateway review-3.md VERDICT=<v>"
