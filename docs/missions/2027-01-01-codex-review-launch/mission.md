# Codex review procedure: human approvals and narrow write access

Id: `laptop-bootstrap/2027-01-01-codex-review-launch`. Framed 2027-01-01 by the pilot (item G5 of the
Agent Mission Workflow change LIGHT-02).

**Request (owner, 2027-01-01)**: « active les sessions directes et lance G5 jusqu'à la PR ».

**Problem**: `docs/agent-workflow.md` §5 starts Codex with `workspace-write` on the whole worktree and without
`approvals_reviewer="user"`. Codex 0.180.0 otherwise defaults to automatic approval review, and the reviewer could
write the sources, criteria and report it judges.

**Result**: a review started by this procedure, without the pilot, has the same guarantees as one started by
`bin/aw herdr launch`:
- §5.1 and §5.4: output path `/tmp/codex-review/<mission slug>-review-$N.md` (folder created, mode 700);
- §5.3: the Codex arguments after `--` are those of `bin/aw herdr launch … --dry-run`; explanations under the block
  corrected to match;
- §5.6: first copy the review, unchanged, to `$M/review-$N.md`, then the existing checks;
- any other passage of the repository made wrong by this. Nothing else.

The recipe is in the Agent Mission Workflow repository, `docs/architecture.md`, section on a project procedure that
starts Codex itself. Check it against Codex 0.180.0 before copying it. The procedure must still work when the mission
is not in the pilot registry: if the `--dry-run` needs a registered mission, say so and give the fixed arguments.

**Limits**: documentation only. Keep the snapshot, environment gate, dialogs left to the user and review format.
Work only in this worktree. Never open, print or stage `group_vars/all/vault/`; the main checkout has the owner's
uncommitted work: do not touch it.

**Mandate**: commit, push of `docs/codex-review-launch`, pull request. No merge. Sensitive subject (permissions):
Codex reviews the committed version **before** the push; the pilot routes that review (cap: 3).

**Checks**: the §5.2 to §5.6 commands tried on a fictitious repository in the scratchpad (earlier test and script:
`evidence/legacy-procedure-test.*` of the LIGHT-02 mission): review written and copied unchanged; writing to sources,
mission and report refused; `approvals_reviewer` is `user` in the session record. Shell blocks pass `bash -n`; repo
hooks pass. Never answer a Codex dialog. Regressions block; no check is weakened.

**Order**
1. Edit, test, write `report.md` here (short, `Verdict:`, `Version:`), local commit (Conventional Commits, hooks on),
   then signal `G5 : REPORT READY <sha>` and wait.
2. After the pilot's message with a favourable Codex verdict: push (alias `github-xgueret`), PR to `main` in English
   without local paths or private data, wait for CI, signal `G5 : PR READY <url> <sha>`.
