VERDICT: CHANGES_REQUESTED
Version: c293dde464b8ec361f8a2bdab5f63b253887c5f3

## Findings

- F2 [major] roles/litellm/README.md:441 — Partially fixed, still open: cleanup checks transfer, HTTP status and the subsequent key count, but never parses the `/key/delete` response. With HTTP 200 and body `not-json`, followed by the expected zero key count, the exact committed block prints `key_delete=200 keys_back_to=0`, the role confirmation and the invitation link, then exits 0. This violates the brief's explicit fail-stop requirement for JSON errors at every request and the assurance at lines 412–413. — Validate the deletion JSON before proceeding; a malformed response must suppress the link and return nonzero, while retaining the credential until cleanup is confirmed. The previously reported deletion-500 bug is fixed: three attempts, retained key, alias fallback, exit 1, no link.
- F4 [major] roles/litellm/README.md:467 — Cleanup is skipped if key generation creates the key but its response is lost or malformed. `TK` stays empty, so the EXIT trap returns immediately at line 437. In the stub's create-then-transfer-error and create-then-invalid-JSON cases, the block exits 1 with no deletion request and no unresolved-key/alias warning. A transfer failure does not establish that the server did not commit the creation; this can leave the temporary admin credential active until expiry. The report's claim that the trap deletes the key on every failure path is therefore too broad. — Track the possibly-created key before issuing generation. On an uncertain outcome, attempt confirmed cleanup through the known alias, or explicitly report unresolved cleanup and the alias recovery command. Preserve fail-stop behavior and suppress the link.

Previous findings: F1 CLOSED (stdin deletion payload; no dummy master/temporary key in external Python arguments); F2 PARTIALLY FIXED as above; F3 CLOSED (all-models warning, zero-model preflight, immediate deletion and fallback-expiry wording beside the command).

## Acceptance criteria

| AC | Status | Proof on the reviewed version |
|---|---|---|
| Brief 1 / AC3, safe documented procedure | NOT_VERIFIED | Exact committed block passes Bash syntax and normal-path stubs. HTTP/transport errors stop without a link; invitation failure triggers deletion; failed deletion/count confirmation retains the key through three attempts and prints alias recovery. F2/F4 leave required error handling incomplete. |
| Brief 2, README regression and committed-value hygiene | VERIFIED | Scoped correction diff inspected; only this procedure changed in the README. All five mission-changed tracked files match the named commit, with no literal key or invitation-token matches; the only e-mail-shaped value is the reserved smoke placeholder `smoke-admin@example.invalid`. Existing adjacent role-repair instructions were not changed. |
| Brief 3, honest account of real-run argv exposure | VERIFIED | Committed report, “Process arguments in the real laptop run”, expressly records the temporary key in Python argv, its local `/proc` exposure and subsequent deletion; historical logs record `key_delete_http=200` and `key_list_count=0`. This is disclosure and corroboration, not an independent audit of that past process. |
| Mission AC1, owner's admin account/e-mail | NOT_VERIFIED | Historical logs support successful user creation and the report records the owner's later sign-in. No live call, personal-value inspection or independent owner-e-mail equality check was performed in this review. |
| Mission AC2, delivery and owner admin sign-in | NOT_VERIFIED | Named report now quotes the owner's confirmation at 18:16:50Z and records successful delivery. Historical onboarding log supports login 303, wrong-password 401 and reuse 401. Actual delivery and owner confirmation were not independently observed. |
| Mission AC4, final service state unchanged otherwise | NOT_VERIFIED | Historical `check-after.log`: PASS, users 1, keys 0, both model counts 0, provider-key env count 0, volume `litellm_pgdata_v2`. Disabled env login is stated in the report but has no stored proof in that log; no live recheck was authorized. |

## Commands run

- `cat` of governing AGENTS.md, CLAUDE.md, workflow, brief, mission, previous review and report; `nl -ba`/`sed` on README → exit 0; read review constraints and procedure.
- `git rev-parse HEAD`; `git status --short`; scoped `git diff a03b04e...c293dde -- roles/litellm/README.md`; `git diff --stat 4eda989...c293dde`; `git diff --check 4eda989...c293dde` → exit 0; named HEAD confirmed, five changed tracked files, brief 2 initially the only untracked file, no whitespace errors.
- `python3 -I` in-memory extraction via `git show c293dde:roles/litellm/README.md`, `bash -n`, then 24 executions through `bash --noprofile --norc` with shell-function Docker/curl stubs and dummy credentials → harness exit 0. Normal path exit 0; 21 HTTP/transport/JSON cases cover seven endpoints, plus model-preflight and null-invitation cases. All ordinary HTTP/transport failures suppress the link. Deletion invalid JSON exits 0 with a link (F2). Generation invalid JSON/transfer failure exits 1 without a deletion request after simulated server creation (F4). Null invitation id also exits 0 with `invitation_id=None` (reservation below). External Python argv checks found neither dummy credential. No actual Docker/curl request occurred.
- Second `python3 -I` in-memory harness of the same block, four post-delete `/key/list` cases (invalid JSON, HTTP 500, transfer failure, non-restored count) → exit 0; every case exits 1, retains the dummy key for three deletion attempts, prints alias recovery and suppresses the link. Sleep was stubbed in both harnesses.
- `python3 -I` byte-equality/pattern scanner using `git show` over the five changed tracked files, plus filtered reads of `create-admin.log`, `invite.log`, `check-after.log`, `smoke-readme-block.log`, `smoke-onboarding.log`, `stub-test-cycle1.log` → exit 0; bytes match, no literal secret/owner-e-mail detected, historical evidence corroborates the successful path and the report's listed five stub modes.

## Not checked

- No real LiteLLM API, make/Ansible, vault, smoke VM, container execution, network access, git writes or additional permission requests. Only this review file was created.
- Exact LiteLLM v1.112.3 internals and alias-delete semantics were not rechecked; findings above depend on the committed Bash control flow and dummy responses, not on a newly assumed library API.
- Historical process execution, pilot message delivery, hook/vault incident and owner sign-in were not independently audited. The corrected block was not run against a real LiteLLM; the report explicitly distinguishes its stub run from the earlier VM run.

## Reservations

- Nonempty string validation is weaker than it appears: `jv` prints JSON null as Python `None`. A stub `/invitation/new` response `{"id":null}` produces a success link ending in `invitation_id=None`. Validate expected response field types/values when tightening the JSON checks; the present review's blocking findings are F2/F4.
- The adjacent pre-existing `/user/update` example at README line 521 still puts the master key in curl argv. It was unchanged by this mission; F1 closure applies to the reviewed restoration block, not to every command in the wider README.
- The report candidly documents argv exposure and now qualifies the vault-script hook incident. Its corrected-procedure verification remains limited by F2/F4, despite the successful-path evidence.
