# Report: Codex review procedure, human approvals and narrow write access

Verdict: PASS for step 1, with one command not run as written (§5.4, see Limits). Codex review 3 (the last) pending.
Version: 18f1b4a (this report and its evidence are added by the next commit)

## Changes

| File | Change |
|---|---|
| `docs/agent-workflow.md` §5.1, §5.4 | Codex writes `/tmp/codex-review/<mission slug>-review-$N.md` (`$OUT`); the folder has mode 700 and is refused if it is a link, someone else's or more open |
| §5.2 | A fresh start refuses an existing `$OUT`, then records the version under review: HEAD and the snapshot hash |
| §5.3 | `--sandbox workspace-write` replaced by a permission profile (read everything, write only `/tmp/codex-review/`, no network) and `approvals_reviewer="user"`; explanations corrected |
| §5.5 | The review format gains a `Version:` line and a fixed last line, `END OF REVIEW` |
| §5.6, §9 | The review is read only once Codex has finished or is gone, checked (verdict and version in the header, fixed last line), then copied unchanged without overwriting; the existing checks follow. A lone saved copy gets the same check. Invalid files are set aside before a retry |
| Header, §1, §2, §5.7 | Passages made wrong by the above |
| `AGENTS.md` | The one review file named by the brief is allowed, in `/tmp/codex-review/` or `<mission>/reviews/`; every other edit stays banned |

- **Fixed arguments.** `bin/aw herdr launch … --dry-run` refuses an unregistered mission, so §5.3 gives the arguments in
  full. One value differs from the dry run: it also makes `<mission>/reviews/` writable, which this procedure does not use.
- **"If a flag is rejected, drop it"** became "stop and report it": dropping a permission argument would bring back the
  wider defaults.

## Review 1 (Codex, on 9d3bf68): CHANGES_REQUESTED

| Finding | Resolution |
|---|---|
| F1 stale or partial output accepted | Fixed in §5.2, §5.4, §5.5, §5.6 and §9. Both reproduced cases are now refused |
| F2 `AGENTS.md` forbids the pilot's review path | Fixed in `AGENTS.md` and workflow §1 |
| F3 claims without evidence | All checks run again; commands, exit statuses and output are below and in `evidence/` |

## Review 2 (Codex, on 32a839c): CHANGES_REQUESTED

| Finding | Resolution |
|---|---|
| F2.1 interrupted write accepted | The review must end with `END OF REVIEW` (§5.5), checked in §5.6; the check on section headings is removed |
| F2.2 `OUT` left in the mission after a reboot | `OUT` never changes: §5.6 checks `review-$N.md` itself when it is the only file left. §9 moves invalid files to the evidence directory before a retry |
| Reservation: quoted verdict rejects a valid review | Verdict and version are read from the second and third non-empty lines only |

## Checks

The test scripts extract the document's shell blocks and run them on throwaway repositories, with codex-cli 0.180.0 and
herdr 0.9.5. Output is complete, with local paths masked. "Block" means `bash` on the named block, after the variables
of §5.

### After review 2: `evidence/test-script-2.txt`, output in `evidence/checks-2.txt`

| Check | Command | Exit and output | Case | Status |
|---|---|---|---|---|
| Shell syntax | `bash -n`, 8 blocks and the §9 command | 0 for each | top of the file | VERIFIED |
| Normal review | blocks §5.1, §5.2, §5.6 | 0; copy identical, `unchanged`, `fresh` | normal | VERIFIED |
| Interrupted write, 5 cuts, including after text under the last heading and inside the last line | block §5.6, copy | 1, `STOP: review missing, incomplete or for another version`, nothing copied | truncated | VERIFIED |
| Other version, no version, unknown verdict | block §5.6, copy | 1, same `STOP`, nothing copied | header | VERIFIED |
| Earlier verdict and version quoted in the text | block §5.6, copy | 0, copy identical | quoted | VERIFIED |
| Review missing | block §5.6, copy | 1, same `STOP` | missing | VERIFIED |
| Output of an earlier attempt | block §5.2 | 1, `STOP: … already exists` | existing | VERIFIED |
| Valid saved copy only | block §5.6 | 0, `unchanged`, `fresh` | saved_valid | VERIFIED |
| Invalid saved copy, then retry | §5.6, §9 command, §5.2, §5.6 | 1, then 0, 0, 0; `OUT` still in `/tmp/codex-review/`; new copy identical | saved_invalid_retry | VERIFIED |
| Partial output, then retry | same | 1, then 0, 0, 0; new copy identical | partial_scratch_retry | VERIFIED |
| Interrupted copy | §5.6, file moved, §5.6 | 1, `STOP: … differs from the review`, file kept; then 0 | interrupted_copy | VERIFIED |
| Source changed; review older than brief | block §5.6, checks | 0 with `CHANGED`; 0 without `fresh` (see Follow-ups) | changed_and_stale | VERIFIED |
| Codex writes the last line from §5.5 | `codex <§5.3 arguments> exec <§5.4 prompt>` | 0; the review ends with `END OF REVIEW`, §5.6 accepts it | codex | VERIFIED, through `codex exec` |
| Repository hooks on 18f1b4a | `git commit` | 0, all applicable hooks `Passed` | `evidence/hooks-2.txt` | VERIFIED |

### From review 1, block §5.3 unchanged since: `evidence/test-script.txt`, output in `evidence/checks.txt`

The §5.5 and §5.6 results in that file are replaced by those above.

| Check | Command | Exit and output | Status |
|---|---|---|---|
| Folder refused | block §5.1 on a mode 755 folder and on a link | 1, `STOP: … is not a private folder of yours` | VERIFIED |
| Start | block §5.3, isolated Herdr session | 0, `env_dirty=0`; the running process has exactly these arguments | VERIFIED |
| Same arguments as `bin/aw` | `diff` with `--dry-run` | 1, only the `reviews/` grant differs | VERIFIED |
| Unregistered mission | `bin/aw … --dry-run` | 2, `FAIL unknown mission` | VERIFIED |
| Writes refused | `bash probe.sh`, run by Codex | `Read-only file system`, `REFUSED` for a source, a new file, `mission.md`, `report.md`, `review-9.md`, `.git/x` | VERIFIED |
| Network refused | `curl` in the same probe | `Could not resolve host`, `NET_REFUSED` | VERIFIED |
| Human approvals | `jq` on the session record | `"approval_policy":"on-request","approvals_reviewer":"user"` | VERIFIED |

### Not run

| Check | Why | Status |
|---|---|---|
| `herdr agent prompt` in an interactive session | see Limits | NOT_VERIFIED |
| Folder owned by another user | needs a second account; condition read only | NOT_VERIFIED |
| Real reboot | simulated: only the saved copy present, nothing in `/tmp` | NOT_VERIFIED |

## Limits

- The interactive session stopped at Codex's "Trust this folder?" dialog for the new test repository. It was not
  answered, as the mission requires, so `herdr agent prompt … --wait` was not run.
- No approval request was triggered: `approvals_reviewer` is proven by the session record, not by a dialog.
- That Codex has finished is read from its Herdr state by Claude Code; no command in §5.6 enforces it. The
  fixed last line catches an interrupted write, not a later rewrite by a session still running.
- A check that writes in the worktree (caches, for example) now fails for Codex and goes under "Not checked".

## Follow-ups (already there before this change, not fixed here)

- §5.6 only prints `CHANGED`, or omits `fresh`, without stopping.
- §5.3 reuses one Codex session for later cycles; the Agent Mission Workflow recipe asks for a new one per review.

## Git

Branch `docs/codex-review-launch`, local commits only. Not pushed, no pull request.
