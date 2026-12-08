# Report — restore the owner's LiteLLM admin account (laptop-bootstrap/2026-12-08-litellm-admin-user)

Verdict: PASS. AC1, AC2, AC3, AC4 and AC-SAFE are VERIFIED. AC2 rests on the owner's confirmation, 2026-12-08T18:16:50Z, relayed by the pilot.
Version: baae110 (branch `docs/litellm-admin-invite`, from `origin/main` @ `4eda989`; only the next commit, which sets this line, follows it)
Deviation (approved): a temporary key was created and deleted in the same script run, seconds apart, owned by the owner's user (pilot ruling 2026-12-08T18:02:36Z, option A). Details in Deviations.

## Executive summary

- Objective: restore a `proxy_admin` account for the owner in the running LiteLLM v1.112.3 (blank database `litellm_pgdata_v2`, env login disabled) through an invitation, and document a tested procedure.
- Done on the laptop: owner user created (`proxy_admin`, owner e-mail, no key); invitation created; link sent to the pilot only. End state: 1 user, 0 keys, 0 models, env login still disabled.
- Finding: `/invitation/new` with the master key fails on a blank database (foreign key on the invitation's creator). A temporary key owned by the new admin works around this. The pilot approved the workaround with conditions.
- Documented: `roles/litellm/README.md`, new subsection "Restore the admin on a blank database (invitation)". It was run verbatim on the smoke VM, together with the full onboarding and sign-in chain.
- Owner sign-in: confirmed 2026-12-08T18:16:50Z (AC2). Nothing remains open in the mission.

## Initial state and scope

- Main checkout: `main` @ `f76087e`, with the owner's uncommitted work (modified vault file, untracked mission folders), left untouched. Work was done in worktree `../laptop-bootstrap-worktrees/litellm-admin-invite`, branch `docs/litellm-admin-invite` from `origin/main` @ `4eda989`, no upstream set.
- Baseline `bin/litellm-check.sh` (17:59Z, before any change): `RESULT=PASS`, `user_list_count=0`, `key_list_count=0`, `model_info_count=0`, `v1_models_count=0`, `db_volume=litellm_pgdata_v2`.
- Out of scope, not touched: `make play`/`ansible-playbook` on the laptop, the vault, `litellm_disable_env_credential_login`, the old volume `litellm_pgdata`, models.

## Work performed

Inspected (container code, v1.112.3, `/app/.venv/lib/python3.13/site-packages/litellm/proxy/`):
- `management_endpoints/internal_user_endpoints.py` `new_user`: `auto_create_key` defaults to `True` (it would create a key and break AC4), so it was sent as `false`. A `password` field is rejected; the password is set through an invitation.
- `proxy_server.py` `new_invitation`, `/onboarding/get_token`, `/onboarding/claim_token`; `management_helpers/user_invitation.py`: the invitation is valid 7 days and single use, and `created_by`/`updated_by` = `user_api_key_dict.user_id or litellm_proxy_admin_name`.
- `schema.prisma` `LiteLLM_InvitationLink`: `user_id`, `created_by` and `updated_by` are all foreign keys to `LiteLLM_UserTable.user_id`.
- `constants.py:1907`: `LITELLM_PROXY_ADMIN_NAME = "default_user_id"`.
- UI bundle: link format `<base>/ui/onboarding?invitation_id=<id>`.
- `auth/login_utils.py:323`: a UI sign-in matches the user name against `user_email`, case-insensitive.

Executed against the laptop's LiteLLM (127.0.0.1:4000). The master key was read with `docker exec litellm printenv LITELLM_MASTER_KEY` into a variable and passed through a file descriptor. The scripts ran from the session scratchpad, outside the repository:
1. 18:00Z `POST /user/new` `{user_email: <owner e-mail>, user_role: proxy_admin, auto_create_key: false, send_invite_email: false}` → 200, `user_id=1b82041f-06e0-4dbb-8a07-e8bce78d646e`, `user_role=proxy_admin`, no key returned.
2. `POST /invitation/new` with the master key → 400 `User id does not exist in 'LiteLLM_UserTable'`. Container log: `Foreign key constraint failed on the field: LiteLLM_InvitationLink_created_by_fkey`. Cause: the master key acts as `default_user_id`, which has no row on this database (only an env UI sign-in creates it).
3. Stopped and asked the pilot (A: temporary key; B: create the `default_user_id` row, which leaves 2 users). Ruling 18:02:36Z: A, with `models []`, `max_budget 0`, `duration 10m`, key value never printed or stored.
4. 18:02:52Z `POST /key/generate` `{user_id: <admin>, models: [], max_budget: 0, duration: "10m", key_alias: "tmp-admin-invite"}` → 200 (expiry 18:12:52Z). `POST /invitation/new` with that key → 200, `created_by` = the admin, expires 2026-12-15T18:02:52Z, `is_accepted=False`. `POST /key/delete` → 200. `GET /user/info` → `role=proxy_admin`, `user_keys=0`.
5. Link (`http://127.0.0.1:4000/ui/onboarding?invitation_id=<redacted>`) written to a 0600 file in the session scratchpad and sent only to the pilot: `hc send t2 'INVITE READY litellm-admin-user <link>'`.

Modified or created (worktree):
- `roles/litellm/README.md`: the Admin UI login intro now points to the new subsection, which holds the procedure, the foreign-key cause, expected outputs, recovery when a step fails, the role check (`proxy_admin` vs `internal_user_viewer`, 2026-11-30) and the final `make litellm-check` expectations.
- `docs/missions/2026-12-08-litellm-admin-user/mission.md` (copied from the main checkout, unchanged) and this report.

Smoke VM (`test/smoke`, allowed without asking):
- `LAPTOP_BOOTSTRAP_TAGS=litellm vagrant up`, then `make smoke-replay TAGS=litellm`: both failed at "Run the LiteLLM Postgres container and wait until it is healthy" (`no_log`). The VM's `community.docker` is 3.7.0 (`ansible-galaxy collection list` inside the VM); that is the likely cause, not investigated further (outside this mission).
- Instead, the two pinned images (same digests as `roles/litellm/defaults/main.yml`) were started by hand on the VM, with dummy values only, on the role's network and volume and on the rendered `/etc/litellm/config.yaml` (`store_model_in_db: true`, `disable_env_credential_login: true`), giving a blank database with 0 users.

## Verification and evidence

Evidence directory, outside git: `~/.local/share/laptop-bootstrap-agent/2026-12-08-litellm-admin-user/` (`create-admin.log`, `invite.log`, `check-after.log`, `smoke-up.log`, `smoke-replay.log`, `smoke-readme-block.log`, `smoke-onboarding.log`). None of them contains the e-mail, a key or an invitation id.

- AC1, owner user, `proxy_admin`, owner e-mail: `GET /user/info?user_id=1b82041f-…` → `user_info_http=200 role=proxy_admin has_email=True user_keys=0` (`invite.log`). Correction (cycle 1): an earlier version of this line said the e-mail had been compared with the hand-off value in `create-admin.log`. That is wrong: that script stopped at the invitation error, before its `/user/info` line, and `create-admin.log` holds no e-mail comparison. E-mail equality rests on two facts: `/user/new` was sent the hand-off value, taken from an environment variable without being printed; and the owner signed in with that e-mail as user name, which LiteLLM matches against `user_email` (`auth/login_utils.py:323`; AC2). VERIFIED (via the owner's sign-in).
- AC2, link produced and relayed: `invitation_new_http=200` (`invite.log`); `hc send t2` exit 0. Owner sign-in and admin pages: owner confirmation relayed by the pilot, 2026-12-08T18:16:50Z, verbatim: « OK admin, je vois les pages admin ». Same chain on the smoke VM: `get_token=200`, `claim_token=200`, `login_db_admin=303`, `login_wrong_password=401`, `link_reuse=401` (`smoke-onboarding.log`). VERIFIED (owner confirmation).
- AC3, README procedure tested, no secret printed. Version reviewed in cycle 1 (`a03b04e`): the bash block was extracted from the README with `awk` and run verbatim on the smoke VM. The only change was `<owner e-mail>` → `smoke-admin@example.invalid`, applied by `sed` and shown by `diff`. It ran as root via `sudo bash -s`, because the vagrant user is not in the docker group. Output: `user_new=200`, `key_generate=200`, `invitation_new=200`, `key_delete=200`, `user_info=200 role=proxy_admin keys=0`, then the link, which is the only intended secret output. Also on the VM: master-key `/invitation/new` → 400 with `LiteLLM_InvitationLink_created_by_fkey` in the logs, confirming the cause stated in the README. The laptop run used the same endpoints and bodies through the scratchpad scripts. VERIFIED.
- AC3 after correction cycle 1: the corrected block was extracted with `awk` and run with dummy credentials against a local Python stub on `127.0.0.1:4999` (no call to the real LiteLLM, no key on the laptop). Edits to the test copy, shown by `diff`: the e-mail placeholder and the port. `docker` was a PATH stub returning a dummy master key. Runs under `strace -f -e trace=execve`. Modes: `ok` → exit 0, link printed, stub logs `delete_ok keys_now=0`. `delete500` → exit 1, one STOP with the alias fallback, no link. `invfail` (invitation 500) → exit 1, no link, the EXIT trap deleted the key (`delete_ok keys_now=0`). `models` (one model present) → exit 1 before any key. `down` (no server) → exit 1 at `/model/info`. In every mode the execve log holds 0 matches for the temporary key, the master key and the e-mail. Evidence: `stub-test-cycle1.log`. The corrected block was not rerun on the smoke VM or the laptop; it calls the same endpoints with the same bodies as the version run verbatim on the VM. VERIFIED (stub).
- AC4, nothing else changed: `bin/litellm-check.sh` after the change → `RESULT=PASS`, `user_list_count=1`, `key_list_count=0`, `model_info_count=0`, `v1_models_count=0`, `provider_key_env_count=0` (`check-after.log`). In the container: `disable_env_credential_login: true` present (count 1), `UI_*` variables count 0. VERIFIED.
- AC-SAFE: no vault content read (one vault-script call by the pre-commit hook, gpg failed, nothing decrypted: see Deviations), no `make play`/`ansible-playbook` on the laptop, owner's main-checkout work untouched, old volume untouched. The e-mail is absent from the versioned files (`grep -c` = 0 on README and mission files). Hooks run at commit. VERIFIED.

## Deviations, risks and limitations

- Temporary key (approved, option A): alias `tmp-admin-invite`, owner = the new admin, `models []`, `max_budget 0`, `duration 10m`. Created 18:02:52Z and deleted in the same script run (`key_delete_http=200`, `key_list_count=0` afterwards). Its value was never printed or written.
- `models: []` on a LiteLLM key means "all models", and `max_budget 0` limits spend, not model access. It had no effect here (0 models). Since cycle 1, the README states this next to the command, requires 0 models before creating the key, deletes the key straight after the invitation, and treats the 10-minute expiry as a fallback only.
- Process arguments in the real laptop run (facts only): the laptop script `invite-via-temp-key.sh` built the `/key/delete` body with `python3 -I -c '…' "$TK"`. The temporary key was therefore in that `python3` process's argv, readable from `/proc` by local users, for the life of that one short process, just before the key was deleted (18:02:52Z, `key_delete_http=200`, `key_list_count=0`). The master key and the e-mail were not in argv: the header went through a file descriptor and the e-mail through an environment variable. The VM onboarding test passed its dummy temporary key on curl's command line (dummy value, smoke VM). Review-1 F1 found the same pattern in the README block; it is fixed there (stdin only).
- The invitation link is a credential until used or expired (2026-12-15T18:02:52Z). It exists only in the scratchpad file and in the pilot's terminal.
- Link base `http://127.0.0.1:4000` assumes the owner opens it on the laptop. Through the homelab reverse proxy, replace the base; the invitation id is the same.
- Hygiene incident (no leak): the first `git commit` ran without the dummy vault password file of `docs/agent-workflow.md` §4.1. The ansible-lint hook went through `ansible.cfg` and called `bin/ansible-vault-pass.sh` once. `gpg` failed ("Cannot allocate memory"), nothing was decrypted or printed, and the commit was refused. It was rerun with `ANSIBLE_VAULT_PASSWORD_FILE` set to the dummy file; all hooks passed.
- Smoke VM: the role's provision fails there with `community.docker` 3.7.0. Not fixed and not part of this mission; worth a BACKLOG entry. The VM was left running (`smoke-down` needs approval); its containers were started by hand.
- The 2026-11-30 viewer-role problem did not show here: `/user/new` with `user_role: proxy_admin` kept the role, as observed on both the laptop and the VM.

## Correction cycle 1 (review-1 on a03b04e: CHANGES_REQUESTED)

- F1 [major], key in Python argv: fixed in `roles/litellm/README.md`. All request bodies, including the delete body with the key, are built from stdin; bearer headers go through a file descriptor. Stub runs: 0 execve matches for any secret.
- F2 [major], no fail-stop: fixed in part (see cycle 2). The block runs in a subshell, and every request checks the transfer, the HTTP status and the JSON. It keeps the key until `/key/delete` answers 200 and `/key/list` is back to the starting count (3 attempts). An EXIT trap deletes the key on the failure paths after `/key/generate` returned a key. Correction (cycle 2): an earlier version of this line said "on every failure path". That was too broad: when `/key/generate` created the key but its answer was lost or malformed, the cycle-1 block left the key in place without a warning (review-2 F4). If deletion fails, the block prints the alias fallback (`POST /key/delete {"key_aliases": ["tmp-admin-invite"]}`, which v1.112.3 `KeyRequest` accepts; aliases are unique) and exits 1 without a link. The link is printed only after deletion and the role check. Stub `delete500` and `invfail` runs confirm it.
- F3 [minor], scope of `models: []`: fixed with a warning next to the command. The block refuses to run when the gateway has models, and it states that budget 0 is not a model restriction.
- Reservations: AC-SAFE wording now names the hook's vault-script call. The AC4 env-login observation (`disable_env_credential_login: true` count 1, `UI_*` count 0) comes from this session's command output after the change; it is not in a stored log. AC1 e-mail evidence corrected (see AC1).

## Correction cycle 2 (review-2 on c293dde: CHANGES_REQUESTED; extra cycle granted by the owner 2026-12-08T19:00:17Z, verbatim « 3e cycle »)

- F2 [major], `/key/delete` answer not parsed: fixed. Deletion is confirmed only when the answer is valid JSON with `deleted_keys` a list of one, `GET /key/list?key_alias=<alias>` counts 0 and the total key count is back to the starting value. Otherwise the block retries (3 attempts), keeps the key value, prints the alias recovery commands and exits 1 without a link.
- F4 [major], key created but `/key/generate` answer lost or malformed: fixed. Each run uses a unique alias (`tmp-admin-invite-<UTC time>-<random>`), marked pending before the call. On any exit with a pending key and no known value, the block deletes by alias, then confirms the alias is gone and the count is back. If it cannot confirm, it prints the alias recovery commands. Checked in v1.112.3: `KeyRequest.key_aliases`, `_enforce_unique_key_alias`, `list_keys(key_alias=…)`, which matches exactly by default, and the delete answer `{"deleted_keys": […]}`.
- Review-2 reservation, `{"id": null}` gave a link `invitation_id=None`: fixed. JSON reads are now typed: `js` requires a non-empty string and `jn` a list; a missing field, null or wrong type stops.
- Review-2 reservation, the pre-existing `/user/update` example in step 1 passes the master key on curl's command line: not changed. That command predates this mission and is outside the scope of this cycle (F2, F4, report claim). It is recorded here for a follow-up.
- Stub test (no call to the real LiteLLM, no key on the laptop): the block was extracted from the README with `awk` (`diff` against the tested file: identical). The test copy changes only the e-mail placeholder and the port (4999). `docker` was a PATH stub, and every run went under `strace -f -e trace=execve`.
  - `ok` → exit 0, link printed; stub `key_created`, `deleted_by_key`, `keys_now=0`.
  - `gen_transfer` (key created, connection closed with no answer) → exit 1, no link; stub `deleted_by_alias`, `keys_now=0`; message `no temporary key left`.
  - `gen_badjson` (key created, 200 `not-json`) → exit 1, no link; stub `deleted_by_alias`, `keys_now=0`.
  - `del_notjson` (key deleted, 200 `not-json`) → exit 1, no link, `NOT confirmed` with alias recovery. Conservative: the stub had in fact deleted the key.
  - `delete500` → exit 1, no link, `NOT confirmed`; key kept by the stub (`keys_now=1`).
  - `invfail` → exit 1, no link, key deleted.
  - `inv_null` → exit 1 (`/invitation/new: no id`), no link, key deleted.
  - `models` → exit 1 before any key.
  - `down` → exit 1 at `/model/info`.
  - In all nine modes the execve log has 0 matches for the temporary key, the master key and the e-mail. Evidence: `stub-test-cycle2.log`. A first run of this test hit `$1: unbound variable` in `key_count` (`set -u`) and stopped every mode before any key; fixed with `${1:-}` before the recorded run.
- Not rerun on the smoke VM or the laptop: the endpoints and bodies are those of the version run verbatim on the VM, plus `GET /key/list?key_alias=` and `POST /key/delete {"key_aliases": …}`, which were checked in the v1.112.3 code only.

## Repository and infrastructure state

- Laptop LiteLLM: mutated as authorized (1 user created, 1 invitation, 1 key created and deleted). No container, config or volume change.
- Branch `docs/litellm-admin-invite`: commit, push and PR as authorized by the mission. No merge.

## Recommended next action

- Mission complete: the owner signed in as `proxy_admin` (AC2). The PR is for the owner to merge.
- Owner decision: `make smoke-down` when the VM is no longer needed.
