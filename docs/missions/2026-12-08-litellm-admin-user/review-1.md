VERDICT: CHANGES_REQUESTED
Version: a03b04e8f2f871564ae02b7b6af0c79d628ca89a

## Findings

- F1 [major] roles/litellm/README.md:431 — The deletion payload passes the full temporary key as Python's `sys.argv[1]`. It is therefore briefly exposed in the process command line, despite the secret-handling assurance at lines 390–393. Header file descriptors do not protect this separate invocation. An in-memory execution of the exact committed block with dummy credentials detected that argument. This fails the brief's AC3 safety requirement. — Build the deletion JSON using stdin or another private file descriptor; keep the key out of external-process arguments and verify with dummy credentials.
- F2 [major] roles/litellm/README.md:432 — The block unconditionally clears `TK` after `/key/delete`, without checking HTTP status or transfer success. It also continues through earlier failed requests. With a simulated deletion response of 500, the exact block printed `key_delete=500`, `keys=1`, then the invitation URL, and exited 0. The instruction to stop at lines 441–443 comes after the executable block and cannot stop a pasted block; the key value needed to retry deletion has already been discarded. This fails the required safe, ordered procedure and cleanup. — Check transport/HTTP/JSON results before dependent steps, retain the temporary key until deletion is confirmed, attempt cleanup on failure, and suppress the final link/success exit until the role and zero-key checks succeed. Keep the 10-minute expiry as fallback and explicitly report unresolved cleanup.
- F3 [minor] roles/litellm/README.md:422 — The README creates a key with `models: []` but omits the report's explicit warning that this means all models. Budget 0 and expiry 10 minutes are present, but readers reusing steps 2–5 for another invitation are not told the scope of the temporary admin credential. — Put the all-models warning beside the command and state the blank/zero-model prerequisite and immediate-deletion safeguards. Do not describe the budget as a model-access restriction.

## Acceptance criteria

| AC | Status | Proof on the reviewed version |
|---|---|---|
| AC1 | NOT_VERIFIED | `create-admin.log` records HTTP 200 and `proxy_admin`; `invite.log` records `has_email=True` and zero user keys. These support account creation, but do not independently establish equality to the owner's hand-off e-mail. No live API call or personal-value inspection was performed. |
| AC2 | NOT_VERIFIED | Report lines 3, 13 and 51 explicitly leave owner sign-in/admin-page confirmation pending. `invite.log` supports invitation creation; `smoke-onboarding.log` records successful claim/login and rejected reuse. Neither proves the owner's sign-in or delivery to the pilot. |
| AC3 | NOT_VERIFIED | Committed README matches the worktree and passes Bash syntax checking. `smoke-readme-block.log` supports the successful path. F1/F2 demonstrate safety failures in the committed block; the exact v1.112.3 implementation could not be independently inspected through the permitted wrapper. |
| AC4 | NOT_VERIFIED | `check-after.log` records `RESULT=PASS`, users 1, keys 0, both model counts 0, provider-key environment count 0, and volume `litellm_pgdata_v2`. The disabled-env-login observation is stated in report line 53 but is absent from that filtered log; no live recheck was authorized for this review. |

## Commands run

- `cat AGENTS.md`, project `AGENTS.md`, `CLAUDE.md`, `docs/agent-workflow.md`, brief, mission and report; `nl -ba`/`sed` on reviewed documents and `bin/litellm-check.sh` → exit 0; reviewed constraints, procedure, evidence claims and check implementation without executing it.
- `git rev-parse HEAD`; `git status --short`; `git diff --stat 4eda989...a03b04e8f2f871564ae02b7b6af0c79d628ca89a`; scoped `git diff` → exit 0; named HEAD confirmed, three changed tracked files, only brief initially untracked.
- `git diff --check 4eda989...a03b04e8f2f871564ae02b7b6af0c79d628ca89a` → exit 0; no whitespace errors.
- `python3 -I` read-only scanner using `git show` for the three changed files → exit 0; working bytes match named commit, no literal key or invitation-token matches; sole e-mail-shaped value is the documented `example.invalid` smoke placeholder. Supplementary `rg -n '@|sk-|invitation_id=|max_budget|models:|hygiene|AC-SAFE|AC2|Nothing|no vault'` on those files → exit 0; matches inspected, no owner e-mail or literal secret found.
- `cat` of `create-admin.log`, `invite.log`, `check-after.log`, `smoke-readme-block.log`, `smoke-onboarding.log` in the report's evidence directory → exit 0; filtered historical evidence agrees with the successful operations described above.
- `python3 -I` in-memory extraction of the committed Bash block, `bash -n`, and two `bash --noprofile --norc` executions with shell-function mocks for Docker/curl and dummy credentials → exit 0; syntax valid, both paths exposed the dummy temporary key as a Python argument; deletion-failure path still printed a link and exited 0. No API/container operation or file creation occurred in this harness.
- `docker image ls --format '{{.Repository}}:{{.Tag}} {{.ID}}'` → exit 0; local LiteLLM image listed.
- `/home/xgueret/.local/libexec/agent-workflow/aw-review-docker -- --entrypoint cat ghcr.io/berriai/litellm:main-stable /app/.venv/lib/python3.13/site-packages/litellm/proxy/management_helpers/user_invitation.py` → exit 2: `aw-review-docker: refused: image must be one of ['nousresearch/hermes-agent:v0.22.5']`. No container started; permissions were not widened.
- Context7 `resolve-library-id` for LiteLLM, then two `query-docs` calls on `/berriai/litellm` for key restrictions and invitation implementation → successful tool responses, no process exit code. Both explicitly returned current documentation because v1.112.3 is not indexed; this is corroboration only, not proof for the pinned version.
- Final `python3 -I` review-format/byte-equality assertions → Python exit 1: the report changed during review. Follow-up byte comparisons and `git rev-parse HEAD; git diff a03b04e8f2f871564ae02b7b6af0c79d628ca89a -- docs/missions/2026-12-08-litellm-admin-user/report.md` → exit 0; HEAD advanced to `d38113680c3d4116355ce6b54f5d3edd9d7053b0`, with only the report updated to record owner confirmation. README and mission still match the reviewed commit. This review remains pinned to the brief's SHA.

## Not checked

- No LiteLLM API calls, make/Ansible, vault access, smoke VM operation, images opened, or live-service mutations. Hooks were not rerun because this review forbids make/Ansible and only permits writing this output.
- Exact pinned implementation of invitation foreign keys, expiry/single use, empty model-list semantics and zero-budget enforcement: image inspection refused as above; Context7 lacked the requested version. Existing smoke logs corroborate the foreign-key failure, seven-day expiry, successful onboarding and rejected reuse.
- Hook-incident logs and main-checkout preservation were not independently inspected. No secret-bearing scratchpad, invitation-link file or owner e-mail was read.

## Reservations

- The report is candid about AC2 pending owner confirmation, the temporary-key deviation, and the hook invoking the vault-password script before gpg failed (line 62). However, line 54's unqualified `AC-SAFE: no vault access ... VERIFIED` should explicitly exclude that disclosed attempt; absence of decryption is reported, not independently established here.
- Budget 0 and duration `10m` match ruling D-INVITE-KEY=A, and historical logs show deletion plus zero remaining keys. This supports the completed run but does not cure the reproducible failure handling in the published procedure.
- The invitation credential is intentionally printed only at the final hand-off step. No finding asks to expose or inspect the real link.
- Concurrent report update: the later `d381136` report records owner confirmation at 18:16:50Z and marks AC2 complete. That update was outside the named version; the AC2 row above describes `a03b04e` only. It does not affect the README findings.
