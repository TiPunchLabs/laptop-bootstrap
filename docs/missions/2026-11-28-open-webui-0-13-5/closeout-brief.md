# Close-out brief — 2026-11-28-open-webui-0-13-5, step S-CLOSE

Pilot: pilotage (agent-workflow). Written 2026-12-03. Owner approval: « go A » (2026-12-03),
covering this close-out only: docs branch, push, PR. Merge is NOT authorized: the owner merges,
or tells you « go merge » explicitly in this session.

## Context

- PR #71 (v0.13.5 bump) merged 4bdc83a; the mission folder is on `origin/main` up to review 3
  (a154b01).
- The owner ran the "Owner apply after merge" block on 2026-11-30. Pilot observed on 2026-12-03,
  after a reboot: `docker ps` shows `ghcr.io/open-webui/open-webui:v0.13.5`.
- `BACKLOG.md` "In progress › Open WebUI v0.13.5" still says the laptop runs v0.13.0.

## Do

1. New worktree from `origin/main` (fetch first), branch `docs/open-webui-0-13-5-closeout`, under
   `../laptop-bootstrap-worktrees/`. Do not touch the main checkout (it is behind and holds
   untracked files of another mission) nor the old worktree `open-webui-0-13-5`.
2. Run the report's post-apply checks, read-only only (no `make play-*`, no sudo, no restart):
   image tag, published port (`0.0.0.0:3030` expected), `/api/version` = 0.13.5, container healthy,
   data present. Anything that needs `pass` or sudo: mark NOT_VERIFIED, do not ask for secrets.
3. Remove the BACKLOG entry (file rule: remove once done); update "Last review" date.
4. Append a "Delivery" section to the mission `report.md`: owner apply 2026-11-30, check results
   with commands and outputs, BACKLOG entry removed, final verdict. Copy this brief into the
   mission folder.
5. Run the project checks that apply to docs (pre-commit on changed files); keep the raw output.
6. Conventional commit(s), push the branch (remote alias `github-xgueret`, check `git remote -v`),
   open a PR. Stop there.

## Limits

- Docs only: no role, playbook or config change. No merge, no tag, no deletion other than the
  BACKLOG entry text.
- Model economy: you may delegate mechanical checks and log parsing to a cheaper subagent
  (Sonnet/Haiku); list each delegation and your own model in the report.

## Deliverable and signal

- `report.md` Delivery section names `Version:` = the PR head SHA, PR number and URL.
- When done or blocked, signal the pilot:
  `hc send t2 "REPORT READY laptop-bootstrap/2026-11-28-open-webui-0-13-5 S-CLOSE <sha> PR #<n>"`
  or `hc send t2 "BLOCKED laptop-bootstrap/2026-11-28-open-webui-0-13-5 S-CLOSE: <reason>"`.
