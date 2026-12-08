# Report — restore the owner's LiteLLM admin account (laptop-bootstrap/2026-12-08-litellm-admin-user)

Verdict: PARTIAL. AC1, AC3 and AC4 are VERIFIED. AC2 is half done: the invitation link was produced and sent to the pilot, but the owner's sign-in is still to be confirmed. The verdict becomes PASS when the owner confirms.
Version: 045b461 (branch `docs/litellm-admin-invite`, from `origin/main` @ `4eda989`; only the next commit, which sets this line and records the hook incident, follows it)
Deviation (approved): a temporary key existed for about 0.2 s, owned by the owner's user (pilot ruling 2026-12-08T18:02:36Z, option A). Details in Deviations.

## Executive summary

- Objective: restore a `proxy_admin` account for the owner in the running LiteLLM v1.112.3 (blank database `litellm_pgdata_v2`, env login disabled) through an invitation, and document a tested procedure.
- Done on the laptop: owner user created (`proxy_admin`, owner e-mail, no key); invitation created; link sent to the pilot only. End state: 1 user, 0 keys, 0 models, env login still disabled.
- Finding: `/invitation/new` with the master key fails on a blank database (foreign key on the invitation's creator). A temporary key owned by the new admin works around this. The pilot approved the workaround with conditions.
- Documented: `roles/litellm/README.md`, new subsection "Restore the admin on a blank database (invitation)". It was run verbatim on the smoke VM, together with the full onboarding and sign-in chain.
- Remaining: the owner signs in through the link and confirms that the admin pages are available (AC2).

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

- AC1, owner user, `proxy_admin`, owner e-mail: `GET /user/info?user_id=1b82041f-…` → `user_info_http=200 role=proxy_admin has_email=True user_keys=0`. The e-mail was checked against the hand-off value without being printed (`create-admin.log`). VERIFIED.
- AC2, link produced and relayed: `invitation_new_http=200` (`invite.log`); `hc send t2` exit 0. Owner sign-in and admin pages: NOT_VERIFIED (waiting for the owner). Same chain on the smoke VM: `get_token=200`, `claim_token=200`, `login_db_admin=303`, `login_wrong_password=401`, `link_reuse=401` (`smoke-onboarding.log`). PARTIAL.
- AC3, README procedure tested, no secret printed: the bash block was extracted from the README with `awk` and run verbatim on the smoke VM. The only change was `<owner e-mail>` → `smoke-admin@example.invalid`, applied by `sed` and shown by `diff`. It ran as root via `sudo bash -s`, because the vagrant user is not in the docker group. Output: `user_new=200`, `key_generate=200`, `invitation_new=200`, `key_delete=200`, `user_info=200 role=proxy_admin keys=0`, then the link, which is the only intended secret output. Also on the VM: master-key `/invitation/new` → 400 with `LiteLLM_InvitationLink_created_by_fkey` in the logs, confirming the cause stated in the README. The laptop run used the same endpoints and bodies through the scratchpad scripts. VERIFIED.
- AC4, nothing else changed: `bin/litellm-check.sh` after the change → `RESULT=PASS`, `user_list_count=1`, `key_list_count=0`, `model_info_count=0`, `v1_models_count=0`, `provider_key_env_count=0` (`check-after.log`). In the container: `disable_env_credential_login: true` present (count 1), `UI_*` variables count 0. VERIFIED.
- AC-SAFE: no vault access, no `make play`/`ansible-playbook` on the laptop, owner's main-checkout work untouched, old volume untouched. The e-mail is absent from the versioned files (`grep -c` = 0 on README and mission files). Hooks run at commit. VERIFIED.

## Deviations, risks and limitations

- Temporary key (approved, option A): alias `tmp-admin-invite`, owner = the new admin, `models []`, `max_budget 0`, `duration 10m`. Created 18:02:52Z and deleted in the same script run (`key_delete_http=200`, `key_list_count=0` afterwards). Its value was never printed or written.
- `models: []` on a LiteLLM key means "all models". It had no effect here (0 models, `max_budget 0`), but the README keeps the budget at 0 and the 10-minute expiry as safeguards.
- The invitation link is a credential until used or expired (2026-12-15T18:02:52Z). It exists only in the scratchpad file and in the pilot's terminal.
- Link base `http://127.0.0.1:4000` assumes the owner opens it on the laptop. Through the homelab reverse proxy, replace the base; the invitation id is the same.
- Hygiene incident (no leak): the first `git commit` ran without the dummy vault password file of `docs/agent-workflow.md` §4.1. The ansible-lint hook went through `ansible.cfg` and called `bin/ansible-vault-pass.sh` once. `gpg` failed ("Cannot allocate memory"), nothing was decrypted or printed, and the commit was refused. It was rerun with `ANSIBLE_VAULT_PASSWORD_FILE` set to the dummy file; all hooks passed.
- Smoke VM: the role's provision fails there with `community.docker` 3.7.0. Not fixed and not part of this mission; worth a BACKLOG entry. The VM was left running (`smoke-down` needs approval); its containers were started by hand.
- The 2026-11-30 viewer-role problem did not show here: `/user/new` with `user_role: proxy_admin` kept the role, as observed on both the laptop and the VM.

## Repository and infrastructure state

- Laptop LiteLLM: mutated as authorized (1 user created, 1 invitation, 1 key created and deleted). No container, config or volume change.
- Branch `docs/litellm-admin-invite`: commit, push and PR as authorized by the mission. No merge.

## Recommended next action

- Owner: open the link, set a password, sign in with the e-mail, check Internal Users shows `proxy_admin` and that the admin pages load, and tell the pilot. That closes AC2, and the verdict becomes PASS.
- Owner decision: `make smoke-down` when the VM is no longer needed.
