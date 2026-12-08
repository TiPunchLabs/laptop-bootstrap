# Correction brief 1 — laptop-bootstrap/2026-12-08-litellm-bare-gateway

Answer /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-bare-gateway/docs/missions/2026-12-08-litellm-bare-gateway/review-1.md (Codex, CHANGES_REQUESTED on 487f9af059e241a72d5fd9c51b61b3e6a340aa64). Same branch, new commits, push (no force), PR #77 stays open, no merge.
Keep the v1.112.3 bump as its own commit (D-LITELLM-VERSION still open for the owner).

- F1 [major] bin/litellm-check.sh: disable inherited xtrace (set +x, and guard against BASH_XTRACEFD / SHELLOPTS / bash -x) before any secret handling; prove with a synthetic credential that stderr/stdout under inherited tracing and `bash -x` contain no credential (test in test/litellm or an equivalent rehearsal). Never use the real key for this proof.
- F2 [major] same script: fail closed on any inspection/parsing failure (command exit status, missing DB mount, unparseable JSON counts, port list failure); state firewall observation unavailability explicitly instead of an aggregate PASS. Tests for each failure path.
- F3 [major] rollback in roles/litellm/README.md and report.md §4: give a procedure whose validation command exists after the revert (keep the check tooling through the rollback, or use a filtered command that survives), and rehearse that literal procedure on the smoke VM.
- Secret hygiene: all repo checks through your dummy-password wrapper only (the §7 incident must not repeat).

Then re-run the VM proof needed for changed parts, update report.md (new Version = new PR head, section « Corrections cycle 1 » mapping F1-F3 to fix + evidence), and: hc send t2 "REPORT READY laptop-bootstrap/2026-12-08-litellm-bare-gateway <sha>" or "BLOCKED litellm-bare <reason>".
