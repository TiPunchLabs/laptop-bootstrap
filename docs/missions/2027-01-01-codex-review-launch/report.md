# Report: Codex review procedure, human approvals and narrow write access

Verdict: PASS for step 1, with one command not run as written (§5.4, see Limits). Codex review pending.
Version: c6f0114 (this report is added by the next commit)

## Changes

| File | Change |
|---|---|
| `docs/agent-workflow.md` §5.1, §5.4 | Codex writes `/tmp/codex-review/<mission slug>-review-$N.md` (`$OUT`); the folder is created with mode 700 and refused if it is a link, someone else's or more open |
| §5.3 | `--sandbox workspace-write` replaced by a permission profile (read everything, write only `/tmp/codex-review/`, no network) and `approvals_reviewer="user"`; explanations corrected |
| §5.6 | The review is first copied unchanged, without overwriting, then the existing checks run |
| Header, §1, §2, §5.5, §9 | Passages that said Codex writes `review-N.md` in the mission |
| `AGENTS.md` | Same correction in Codex's own instructions |

Two points to review:

- **Fixed arguments.** `bin/aw herdr launch … --dry-run` refuses an unregistered mission (`FAIL unknown mission`,
  exit 2), so §5.3 gives the arguments in full. Compared with the dry run of this mission, one value differs: the dry
  run also makes `<mission>/reviews/` writable. The procedure does not use that folder, so it is left out.
- **"If a flag is rejected, drop it"** became "stop and report it": dropping a permission argument would now bring back
  the wider defaults.

## Checks

Commands were extracted from the document and run on a throwaway repository, with herdr 0.9.5 and codex-cli 0.180.0.

| Check | Result | Status |
|---|---|---|
| `bash -n` on all 8 shell blocks | no error | VERIFIED |
| §5.1 folder, §5.2 snapshot | exit 0; folder mode 700 | VERIFIED |
| §5.3 start, in an isolated Herdr session | `env_dirty=0`, agent started; the process arguments are those of the document | VERIFIED |
| Review written by a real Codex session with the §5.3 arguments and the §5.4 prompt text | review written in `/tmp/codex-review/` | VERIFIED, through `codex exec` |
| Writes to a source, a new file, `mission.md`, `report.md`, `review-9.md`, `.git` | all 6 refused; network refused | VERIFIED |
| Session record | `approvals_reviewer: user`, `approval_policy: on-request`, network restricted | VERIFIED |
| §5.6 normal case | copy identical, `unchanged`, `fresh` | VERIFIED |
| §5.6 failures: different copy already there, review missing | `STOP`, exit 1 | VERIFIED (missing review: tried with `cp -n`, before the switch to `--update=none`) |
| §5.6 failures: source changed, review older than the brief | `CHANGED`; no `fresh` | VERIFIED |
| Repository hooks on the commit | passed, none skipped by hand | VERIFIED |
| §5.4 `herdr agent prompt` in an interactive session | not run | NOT_VERIFIED |

## Limits

- The interactive session stopped at Codex's "Trust this folder?" dialog for the new test repository. It was not
  answered, as the mission requires, so `herdr agent prompt … --wait` was not run.
- No approval request was triggered: `approvals_reviewer` is proven by the session record, not by a dialog.
- A check that writes in the worktree (caches, for example) now fails for Codex and goes under "Not checked".
- §5.3 still reuses one Codex session for later cycles, while the Agent Mission Workflow recipe asks for a new one per
  review. Not changed: outside the request, and the permissions are the same.

## Git

Branch `docs/codex-review-launch`, local commits only. Not pushed, no pull request.
