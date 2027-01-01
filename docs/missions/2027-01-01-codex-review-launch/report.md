# Report: Codex review procedure, human approvals and narrow write access

Verdict: PASS for step 1, with one command not run as written (§5.4, see Limits). Codex review 2 pending.
Version: 4660c13 (this report and its evidence are added by the next commit)

## Changes

| File | Change |
|---|---|
| `docs/agent-workflow.md` §5.1, §5.4 | Codex writes `/tmp/codex-review/<mission slug>-review-$N.md` (`$OUT`); the folder has mode 700 and is refused if it is a link, someone else's or more open |
| §5.2 | A fresh start refuses an existing `$OUT`, then records the version under review: HEAD and the snapshot hash |
| §5.3 | `--sandbox workspace-write` replaced by a permission profile (read everything, write only `/tmp/codex-review/`, no network) and `approvals_reviewer="user"`; explanations corrected |
| §5.5 | The review format gains a `Version:` line |
| §5.6, §9 | The review is read only once Codex has finished or is gone, checked (verdict, version, all sections), then copied unchanged without overwriting; the existing checks follow |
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

## Checks

`evidence/test-script.txt` extracts the document's shell blocks and runs them unmodified on a throwaway repository, with
codex-cli 0.180.0 and herdr 0.9.5. `evidence/checks.txt` is its full output, with local paths masked; the section column
names the heading there. "Block" means `bash` on the named block, after the variables of §5.

| Check | Command | Exit and output | Section | Status |
|---|---|---|---|---|
| Shell syntax | `bash -n`, 8 blocks | 0 for each | bash -n | VERIFIED |
| Output folder | block §5.1 | 0, `700 directory`; mode 755 and link: 1, `STOP: … is not a private folder of yours` | 5.1 (two sections) | VERIFIED |
| Output of an earlier attempt | block §5.2 with `$OUT` present | 1, `STOP: … already exists` | F1, first | VERIFIED |
| Normal snapshot | block §5.2 | 0, version recorded | 5.2 | VERIFIED |
| Start | block §5.3, isolated Herdr session | 0, `env_dirty=0`; the running process has exactly these arguments | 5.3 | VERIFIED |
| Same arguments as `bin/aw` | `diff` with `--dry-run` | 1, only the `reviews/` grant differs | same arguments | VERIFIED |
| Unregistered mission | `bin/aw … --dry-run` | 2, `FAIL unknown mission` | same arguments | VERIFIED |
| Review written | `codex <§5.3 arguments> exec <§5.4 prompt>` | 0, complete review with the right version | real Codex session | VERIFIED, through `codex exec` |
| Writes refused | `bash probe.sh`, run by Codex | `Read-only file system`, `REFUSED` for a source, a new file, `mission.md`, `report.md`, `review-9.md`, `.git/x` | real Codex session | VERIFIED |
| Network refused | `curl` in the same probe | `Could not resolve host`, `NET_REFUSED` | real Codex session | VERIFIED |
| Human approvals | `jq` on the session record | `"approval_policy":"on-request","approvals_reviewer":"user"` | real Codex session | VERIFIED |
| Partial file (3 cuts), other version | block §5.6, copy | 1, `STOP: review missing, incomplete or for another version`, nothing copied | F1, second | VERIFIED |
| Review missing | block §5.6, copy | 1, same `STOP` | review missing | VERIFIED |
| Normal copy | block §5.6, copy, then `cmp` | 0 and 0; checks: `unchanged`, `fresh` | normal case | VERIFIED |
| Resume with only `review-1.md` | block §5.6, copy | 0 | resume | VERIFIED |
| Different `review-1.md` present | block §5.6, copy | 1, `STOP: review not copied`, file kept | never overwritten | VERIFIED |
| Source changed; review older than brief | block §5.6, checks | 0 with `CHANGED`; 0 without `fresh` (see Follow-ups) | last run sections | VERIFIED |
| Repository hooks on 4660c13 | `git commit` | 0, all applicable hooks `Passed` | `evidence/hooks.txt` | VERIFIED |
| `herdr agent prompt` in an interactive session | — | not run | — | NOT_VERIFIED |
| Folder owned by another user | — | not run, condition read only | — | NOT_VERIFIED |

## Limits

- The interactive session stopped at Codex's "Trust this folder?" dialog for the new test repository. It was not
  answered, as the mission requires, so `herdr agent prompt … --wait` was not run.
- No approval request was triggered: `approvals_reviewer` is proven by the session record, not by a dialog.
- That Codex has finished is read from its Herdr state by Claude Code; no command in §5.6 enforces it. A file cut in the
  middle of its last section would pass the completeness check, so that state matters.
- A check that writes in the worktree (caches, for example) now fails for Codex and goes under "Not checked".

## Follow-ups (already there before this change, not fixed here)

- §5.6 only prints `CHANGED`, or omits `fresh`, without stopping.
- §5.3 reuses one Codex session for later cycles; the Agent Mission Workflow recipe asks for a new one per review.

## Git

Branch `docs/codex-review-launch`, local commits only. Not pushed, no pull request.
