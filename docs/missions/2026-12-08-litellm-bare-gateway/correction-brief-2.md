# Correction brief 2 — laptop-bootstrap/2026-12-08-litellm-bare-gateway

Answer /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/review-2.md (Codex, CHANGES_REQUESTED on 42b748927fb9f11d50f75a3b318a5bbcb0b60d9a). F1 closed. This is correction cycle 2; the review cap is 3, so close everything now.

- F2 [major, open] bin/litellm-check.sh: keep curl's exit status and fail on any transfer failure regardless of captured HTTP status/body; require list-valued catalogue fields (a string/object/null for data → schema error, never count 0). Tests for transfer failure and each wrong field type on every route used (readiness, model info, models, key list, user list…).
- F3 [major, open] roles/litellm/README.md + report §4: publish exactly the rehearsed separate-worktree rollback (fetch, worktree add from origin/main, revert, PR, merge), never operating in the owner's dirty main checkout; then the explicit step to bring the main checkout up to date after the rollback merge (same autostash pattern as §8, for the owner). The claim "exact sequence rehearsed" must be literally true: rehearse the published commands (VM + git) and keep that evidence.
- Secret hygiene unchanged (dummy-password wrapper; synthetic keys only in tests).

Then update report.md (new Version, « Corrections cycle 2 » mapping F2/F3 to fix + evidence) and: hc send t2 "REPORT READY laptop-bootstrap/2026-12-08-litellm-bare-gateway <sha>" or "BLOCKED litellm-bare <reason>".
