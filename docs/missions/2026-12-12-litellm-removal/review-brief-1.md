# Review brief 1 — 2026-12-12-litellm-removal (step C5)

- Mission: `mission.md` (this folder), incl. the owner decisions D-LB-LITELLM-RM and G1 at the end.
- Manifest: `deletion-manifest.md`. Report: `report.md`. Evidence: `evidence/`.
- Version under review: `daddbd6f6cf7beced832f8be03bf01d67a27c8b9` (branch `chore/remove-litellm`, PR #80). Content head `7f37c51`; `daddbd6` only sets the report version line.
- Diff range: `git diff origin/main...daddbd6` (base 18f8f6b).
- Cycle: 1 of max 2 correction cycles.

## Check

1. AC2: tracked files outside `docs/missions/` contain no `litellm` (`git grep -il litellm daddbd6 -- . ':!docs/missions'`); the shared edits (bootstrap tasks, vars.yml, Makefile, Vagrantfile, README, CLAUDE.md, BACKLOG.md, smoke guide) remove only LiteLLM parts and leave the playbook coherent (syntax-check / lint evidence in report); `roles/docker_port_filter/` intact and still used by open_webui and portainer.
2. AC1/AC3/AC4/AC5/AC6: the evidence files support each manifest item's removal in the required order (containers before firewall, disable before stop), the OPEN-WEBUI and PORTAINER chains unchanged (`evidence/docker-user-diff.txt`), K1-K3 kept, nothing outside the manifest removed, main checkout and vault file untouched. Read-only host checks you can run are welcome (`docker ps -a`, `docker volume ls`, `docker images`, `ss -ltn`, `systemctl list-unit-files`, `git worktree list`); no sudo, no mutation.
3. The repository is PUBLIC: flag any secret, key value, token or sensitive personal data in the diff or evidence.
4. Report accuracy: no claim without evidence; deviations stated.

## Output

Write only `review-1.md` in this folder: first lines `VERDICT: PASS|PASS_WITH_RESERVATIONS|CHANGES_REQUESTED`, `Version: daddbd6f6cf7beced832f8be03bf01d67a27c8b9`; findings `F<k> [blocker|major|minor] file:line — problem — expected fix`; AC1-AC7 table with VERIFIED/NOT_VERIFIED and proof. Edit nothing else, no commit.
When done: `hc send t7j "LITELLM-RM REVIEW-1 READY <verdict>"`.
