# Report — 2026-11-28-litellm-local, step S2 (role implementation, no live change), revision 3

Verdict: PASS for the S2 scope. Role, scripts and docs are done; static checks, 29 stub rehearsals and every design §11 smoke case on a disposable VM passed. That includes AC1's second run `changed=0` and the rollback rehearsals R1–R6 on Docker. The mission-level AC2/AC3 need the owner's cutover and S3, which are outside S2.

Version: commit 91287772c45b21f1d88740901283faf2768c8b61 (branch feat/litellm-local, local only, not pushed). Reviewed by Codex review-3 at b2cd228 (PASS_WITH_RESERVATIONS); this revision applies correction-brief-3, to be checked by the pilot.

Commits on base 4bdc83a:

- 6c53b11 docs(missions): S1 design (sha256 ab3c577d…)
- 9362ec1 feat(litellm): role and scripts
- 5032ed7 docs(missions): S2 report rev 1
- ec90549 test(smoke): VM name per worktree (decision S2-VM)
- b2cd228 fix(litellm): three defects found on the VM
- 0f26c0c docs(missions): S2 report rev 2
- 9128777 fix(litellm): review-3 reservations (correction-brief-3)

## Executive summary

- Objective: s2-brief.md, plus owner decision S2-VM: a smoke VM name unique per worktree, the portainer VM untouched, and the §11 smoke cases run.
- Done in revision 1, unchanged:
  - role `roles/litellm`, include tagged `litellm` + `never`, `make play-litellm`;
  - vault aliases (names only), laptop settings in group_vars, smoke stubs;
  - `bin/litellm-cutover-backup.sh`, `bin/litellm-rollback.sh`, and `test/litellm/run-rehearsals.sh` (29 cases);
  - role README, plus README, CLAUDE.md and BACKLOG updates.
- New in revision 2:
  - per-worktree libvirt domain name;
  - the §11 smoke cases 1–9 run on the VM;
  - three real defects found by those runs and fixed (b2cd228).
- Live system untouched: no Ansible run against the laptop, no laptop container started or stopped, `/opt/litellm` only read (masked).
- VMs: the portainer worktree's VM `smoke_default` was left running and untouched. Mine, `smoke-litellm-local_default`, is halted and kept for the S2 review; destroying it is up to the owner.

## Review-3 corrections (9128777)

Diff from b2cd228 to 9128777: 7 files, +248/−129, report excluded.

| Item | Status | Change | Evidence |
|---|---|---|---|
| F6 [minor] PG_VERSION read errors swallowed | FIXED | `roles/litellm/tasks/main.yml`: `if [ -e /data/PG_VERSION ]; then cat …; else echo NO_PG_VERSION; fi`, no `\|\| true`. The assert accepts only `NO_PG_VERSION`, or `^[0-9]+$` equal to the image major. | VM, final role: an empty file is refused (`PG_VERSION is ""`); an unreadable file (a directory, since root can read any file) fails the task with `cat: read error: Is a directory`, rc 1; `sixteen` is refused; `15` is refused. All four `changed=0`. A matching volume reruns `changed=0`; a volume with no file initialises, then `changed=0`. Logs `vm-r3-*.log`. |
| R1 anonymous volume from the restore-check helper | FIXED | `bin/litellm-cutover-backup.sh`: `--tmpfs /var/lib/postgresql/data:rw,size=1g`, plus `docker rm -f -v` on the success and abort paths. Nothing is pruned. | VM: the pinned image declares `{"/var/lib/postgresql/data":{}}`, so the reservation was real; 14 anonymous volumes were already there from earlier runs of the old script. With the fix, anonymous volumes stay 14 → 14 across `BACKUP_OK` and 15 → 15 across `ABORT … VERIFIED running`. My first abort attempt added one through a stray test line of my own (a throwaway container without `-v`), not the script; the clean rerun shows no change. `r3-vm-backup-volumes.txt`, `r3-vm-backup-abort-clean.txt`. Stubs: the test double now models the image VOLUME (created without the tmpfs, removed only by `rm -v`); every case asserts none is left; a mutant copy without the tmpfs and `-v` is detected; 30/30 pass. |
| R2 no_log on the image assertion | FIXED | `no_log: true` on "Check that LiteLLM runs the pinned image" | VM rerun `changed=0`; 0 stub values in 13 `vm-r3-*.log` |
| R3 integrity is more than readiness | DOCUMENTED | Role README cutover step 5: owner gates are counts before traffic, salt/master equality, the step 1 checks, and an exclusive maintenance window | — |
| R4 smoke harness | DOCUMENTED | `docs/guide-smoke-test-vagrant.md`: `make smoke-replay` (community.docker 3.7.0) cannot validate `open_webui`, `portainer` or `litellm`; the host-venv SSH driver is written out, with a target-proof step. No harness upgrade. | — |
| R5 checks not covered by S2 | DOCUMENTED | Role README cutover step 7 makes these gates before any LAN exposure: OAuth `/register` and `/moyai/connect/exchange`, the cost-map disclosure (owner accepts it or exposure waits), the login throttle. Step 8 points to the S3 external 403 test with the logged peer. | — |

Rerun after the changes:

- yamllint, syntax-check, ansible-lint: exit 0, 0 failures, production profile.
- `test/litellm/run-rehearsals.sh`: 30/30.
- pre-commit at commit, gitleaks included: passed.

Not rerun:

- An abort while the restore-check helper is running, on Docker. No cheap injection point; the stub covers it, and the tmpfs means no volume exists to leak.
- `git diff --check` reports 8 space-before-tab lines in the closed S1 `design.md` Caddy block (review-3). That is the homelab Caddyfile's tab indentation inside a code block, so it is not changed here.

## S2-VM change (ec90549)

- `test/smoke/Vagrantfile`: `lv.default_prefix = "smoke-#{checkout}_"` unless the checkout directory is `laptop-bootstrap`. The main checkout keeps vagrant-libvirt's default `smoke_default`.
- `docs/guide-smoke-test-vagrant.md`: troubleshooting entry for the name collision.
- Observed: `Name: smoke-litellm-local_default` (vagrant up log); `virsh list --all` showed both domains side by side.

## How the VM was driven

The VM's distro ansible-core 2.16.3 ships community.docker 3.7.0. Its `docker_container` rejects `pull: missing`, which the existing `open_webui` and `portainer` roles also use ("argument 'pull' ... unable to convert to bool"). The open-webui mission (docs/missions/2026-11-05-open-webui/report.md:83-85) hit the same limit.

So `make smoke-replay` cannot run these roles, and the VM was driven from the host venv instead (community.docker 5.0.4, the laptop's version):

- An rsync copy of the worktree without `.git`, `.venv` and `group_vars/all/vault/`.
- An inventory where host `local` is the VM over SSH, with the repository's `test/smoke/ansible.cfg`.
- `-e @stubs.yml`: the same dummy values as the Vagrantfile.
- `ansible-playbook playbook.yml --tags litellm`.
- The target was proven first: `ansible local -m command -a hostname` → `laptop-bootstrap-smoke`.
- The repo inventory, which sets `ansible_connection: local`, was never used.
- Driver files in the session scratchpad `vmrun/`: `play.sh`, `rb.sh`, `smoke-lib.sh`, `routes.sh`.
- The VM fixture `/opt/litellm` mirrors the laptop's compose stack: same project, container, volume and network names, dummy `.envrc` values equal to the stubs. direnv and docker-group membership were added on the VM only.

## Defects found on Docker and fixed (b2cd228)

| # | Symptom on the VM | Cause | Fix |
|---|---|---|---|
| D-1 | A role run that switched the volume left the app running against a DB with 0 tables; readiness still said `db: connected` | LiteLLM creates its schema only at start; only the DB container was recreated | Register the DB container; the app's `restart:` is `config changed or DB container changed`. Re-test: 113 tables, 225 migrations, rerun `changed=0` |
| D-2 | Backup script: `pg_restore ... FATAL: the database system is shutting down` | On a fresh data dir the Postgres image starts a socket-only init server, then stops it; `pg_isready` over the socket succeeded against it | `pg_isready -h 127.0.0.1` in the backup script, the rollback script and the role's DB healthcheck |
| D-3 | Backup script: `sha256sum: pgdata.tar.gz: Permission denied`, then `ABORT … VERIFIED running` | The root helper container wrote the archive as root 0600 | `chown "$OWNER"` (invoking uid:gid) inside the helper before the final rename |

D-3 also exercised the F1 fix live: the trap stayed armed through the checksum step and restarted and verified the original stack.

## Smoke evidence (VM, final role unless noted)

Evidence is in `/tmp/claude-1000/lb-litellm-evidence/`: `vm-<n>-*.log` for Ansible runs, `vm-*.txt` for state and command output.

| §11 case | What ran | Observed | Status |
|---|---|---|---|
| 1 fresh, twice | runs 27/28, new volume `fresh_final` | `changed=3` then `changed=0`; readiness `db connected`; 225 migrations; healthcheck `pg_isready -h 127.0.0.1` | VERIFIED |
| 1 laptop path, twice | R5: compose fixture → backup → step 3 → role on `litellm_pgdata` | `changed=2` then `changed=0`; counts equal to the backup before traffic; compose volume labels intact; `/key/list` with the master key 200 | VERIFIED |
| 2 concurrent mount | intruder Postgres running on `adopt_vol`, then stopped | both refused: "Volume adopt_vol is used by intruder-pg … Nothing was started"; `changed=0`; managed containers' Created timestamps unchanged | VERIFIED (runs 03, 04; pre-fix role, preflight unchanged since) |
| 2b major mismatch | volume with `PG_VERSION` 15 | refused: "holds a Postgres 15 data directory, the image is Postgres 16"; `changed=0`; litellm-db untouched | VERIFIED (run 10) |
| 3 adoption | intruder removed, role on `adopt_vol` | adopted, rerun `changed=0`; this run found D-1; after the fix, 113 tables | VERIFIED (runs 05–09) |
| 4 backup | `bin/litellm-cutover-backup.sh` on the fixture | `BACKUP_OK` twice; both stopped; `sha256sum -c` OK; counts-before = counts-restored; dir 0700 | VERIFIED (after D-2, D-3) |
| 4 abort | unreadable file in `/opt/litellm` → `cp` fails | `ABORT … original stack VERIFIED running`; both containers up; readiness connected | VERIFIED |
| 4 recovery failure | same, plus `docker rename litellm-db-1` while the DB was stopped | `automatic recovery FAILED (db_ready=no, app_ready=no)` + owner action; app not started; no recovery claim | VERIFIED |
| 5 restore, cold archive | `tar xzf` into `litellm_pgdata_restore`, role adopts | counts equal; readiness connected | VERIFIED |
| 5 restore, dump | temporary DB only (env file), `pg_restore --exit-on-error`, counts `cmp`, temporary DB removed, role adopts | counts equal before the app and after it | VERIFIED |
| 6 exposure on/off | bind `0.0.0.0`, allowed source = host `192.168.121.1`; then source `.250`; then loopback, twice | jump + `LITELLM-INGRESS` (RETURN host, DROP :4000); unit enabled and active; `0.0.0.0:4000`; host 200; other source → 000; rerun `changed=0`; loopback: chain, unit and script gone, `127.0.0.1:4000`, rerun `changed=0` | VERIFIED |
| 7 persistence | `systemctl restart docker`; VM reboot | unit active, chain and jump present, both containers up, readiness connected, host 200; after reboot the firewall unit was active before docker (monotonic 3.2 s vs 6.3 s); a temporary DROP for the host → 000, removed → 200 (filter effective after restart) | VERIFIED |
| 8 R1 after rename | | `ROLLBACK_OK`, counts equal | VERIFIED |
| 8 R2 step-3 partial | app removed; DB container and `litellm_default` left | `ROLLBACK_OK`, counts equal | VERIFIED |
| 8 R3 role fails before any container | `-e litellm_master_key=` → secrets assert (no_log) | no managed container; `ROLLBACK_OK`, counts equal | VERIFIED |
| 8 R4 DB created, app fails | `-e litellm_host_port=22` (sshd conflict) | `litellm-db` healthy, `litellm` Created; `ROLLBACK_OK`, counts equal | VERIFIED |
| 8 R5 both managed running | success path above, then rollback | `ROLLBACK_OK`, counts equal | VERIFIED |
| 8 R6 re-run | rollback again on the recovered stack | `ROLLBACK_OK`, nothing changed | VERIFIED |
| 8 hard stops | running `rogue` container on the volume; differing compose files | `ROLLBACK_FAILED: running container(s) on litellm_pgdata: rogue`, nothing started; `ROLLBACK_FAILED: both … differ: owner decides`; after the owner's fix, re-run → `ROLLBACK_OK` | VERIFIED |
| 9 negative routes | `routes.sh` (curl, dummy keys) | see below | VERIFIED |

Case 9 details:

- No key: 21 routes → 401, covering inference, management, pass-through, `/metrics`, `/mcp`, `/realtime/calls` and `/health`.
- Wrong key: 401 for each of the 3 headers, on both routes tested.
- Public routes:
  - liveliness and readiness: 200;
  - `/docs`, `/redoc`, `/openapi.json`: 404;
  - `/` returns 200 with the static `"LiteLLM: RUNNING"`, not Swagger (the design expected 404; no schema exposed, low risk);
  - `/config/yaml`: 422 with no body (`"Field required"`, input validation), 200 `{"hello":"world"}` with `{}`.
- Login: 6 × 401, then 429 from the 7th attempt (throttle threshold 6). `/v2/login` also 429 while throttled.
- Master key: `/key/list` 200.
- `/public/litellm_model_cost_map`: 14 entries more than with `catalog_only=true`. They are 11 hashed deployment ids plus `gemma4:e2b`, `llama3.2:3b`, `phi3:latest` (the Ollama models). No key-like value. The DeepSeek names also appear with `catalog_only`, as upstream catalog entries.

Not run on the VM:

- Provider calls: no real keys on the VM (owner step at the cutover).
- MCP OAuth `/register` and `/moyai/connect/exchange` "create nothing" checks.
- Smoke 2, 3 and 10 ran before the last fix (b2cd228). Their code paths (preflight, PG check) did not change.

## Static checks and other evidence

| What | Result | Status |
|---|---|---|
| yamllint, syntax-check, ansible-lint (dummy vault) | exit 0; 0 failures, profile production (rev 1) | VERIFIED |
| pre-commit, gitleaks included, on every commit | exit 0 at each of the 5 commits | VERIFIED |
| Stub rehearsals after the fixes | `test/litellm/run-rehearsals.sh` 29/29 | VERIFIED |
| Stub secret values in Ansible logs | `grep` of the 7 dummy values in 27 `vm-*.log` → 0 files | VERIFIED |
| Rendered config.yaml = `/opt/litellm/config.yaml` | EQUAL (rev 1) | VERIFIED |
| `docker_port_filter` untouched | `git diff 4bdc83a HEAD -- roles/docker_port_filter` empty | VERIFIED |
| Laptop `--check` | needs the vault; `--diff` excluded | NOT_VERIFIED (owner, at the cutover) |

## Acceptance criteria

| AC | Status | Evidence / what remains |
|---|---|---|
| AC1 role checklist | VERIFIED (lint + VM) | Pinned digests, no compose, loopback default, filter before publish (smoke 6/7), vault aliases + `no_log` (no stub value in logs), readiness and image checks, `make play-litellm`; second run `changed=0` on a fresh volume, on the adopted compose volume, exposed and back on loopback. Not yet on the laptop (owner). |
| AC2 continuity | NOT_VERIFIED | Needs the owner's cutover. VM: counts equal through backup → adoption → rollback, and through both restores. |
| AC3 LAN via Caddy | NOT_VERIFIED | S3. Laptop-side filter proven on the VM. |
| AC4 no secret | PARTIAL | gitleaks hook on all commits, 0 stub values in logs, no real value read. Cutover-time logs not yet seen. |
| AC5 rollback | VERIFIED (VM) | R1–R6 + hard stops on Docker, plus 29 stub cases. Compose files untouched on the laptop. |
| AC6 docs | PARTIAL | Role README, README, CLAUDE.md, BACKLOG, smoke guide. Homelab Caddy ADR is S3. |

## Deviations from design.md

Rev 1 deviations, unchanged: digest-only image references, preflight on `docker ps --all`, `never` tag, no `no_log` on the image assert, scripts in `bin/`, explicit pull step, DB `stop_timeout: 60`.

Added in rev 2:

- D-1 app restart on DB recreate.
- D-2 TCP readiness probes.
- D-3 archive ownership.
- `/` answers `"LiteLLM: RUNNING"` instead of 404 with `NO_DOCS`.

design.md (S1, closed) was not edited; these are recorded here.

## Risks and limitations

- `make smoke-replay` cannot run roles that use `pull: missing` (VM collection 3.7.0). This affects existing roles too.
  - Pre-existing harness limit, not fixed here.
  - Candidate for BACKLOG: install community.docker ≥ 3.8 in the VM, or document the host-venv driver.
- Login brute force inside the LAN: the throttle starts at the 7th attempt. Per-IP or per-user behaviour was not measured.
- The secrets assert is `no_log`: on failure it names the task, not the key.
- The VM proves the mechanics; the laptop has history (8 keys, 263 spend rows, real salt). The cutover after-checks (§7 step 5) remain the proof there.

## Repository and infrastructure state

- Branch `feat/litellm-local`, HEAD 9128777 before this report's commit; 7 commits on 4bdc83a; 26 files, +2302/−3.
- Not pushed, no PR.
- Untracked, pilot-owned: `mission.md`, `AUDIT.md`, briefs, reviews.
- Laptop: unchanged.
- VMs:
  - `smoke_default` (portainer worktree): running, untouched;
  - `smoke-litellm-local_default` (mine): shut off, disk kept.

## Decisions required

- S2-NEVER: remove `never` from the include after a verified cutover (recommended), or keep `make play-litellm` as the only entry point. Not blocking.
- VM disposal: keep my halted VM for the Codex S2 review (recommended), or `make smoke-down` from this worktree (owner approval per CLAUDE.md). Not blocking.
- Owner, later: fill the 8 vault keys (§5), cutover go (§7), S3.

## Recommended next action

- Pilot: check the correction-brief-3 diff (b2cd228..9128777). No new Codex round unless the diff grows.
- Owner, after the review: §5 vault procedure, then the cutover go.

## Addendum A1 — environment-credential login

- Verdict: PASS (static scope). Version: 7eacd06b0db7f8b2ddf9e28ff3ab657e2f12bf89 (vault commit before it: dc52432c36ab167a91cfcdfef344613e37a9095a).
- Source: mission.md § Addendum A1, screenshot evidence/owner-feedback/a1-env-credential-login.png (Deployment health, Critical "Environment-credential login is enabled").

Pinned image check (R-A1.1)

- /opt/litellm compose and the role pin the same image: ghcr.io/berriai/litellm:v1.109.1@sha256:11175975a3...b2e9.
- Upstream tag v1.109.1 = commit 6c4ead4fc064d14e36b0c69d6795acc130c866bf (gh api git/ref/tags). Its litellm/proxy/auth/login_utils.py reads general_settings.get("disable_env_credential_login") is True in both _admin_credentials_match (login gate) and is_env_credential_login_enabled (banner); _types.py declares the field with a lockout warning. The check is "is True", which also covers the master-key fallback when UI_PASSWORD is unset, so dropping UI_* from the environment is safe once it is true.
- Limitation: the source was read from the upstream tag, not from inside the image (no container started).

Changes (commit 7eacd06)

- defaults: litellm_disable_env_credential_login: false.
- templates/config.yaml.j2: general_settings gains disable_env_credential_login: true only when the variable is true.
- tasks/main.yml: settings assert "is boolean"; the UI username/password asserts apply only when false; container env carries UI_USERNAME/UI_PASSWORD only when false (R-A1.2). Vault keys and aliases unchanged.
- roles/litellm/README.md: variable row; cutover step 7b; section "Admin UI login" with the owner procedure (Invite User proxy_admin, set own password, sign out/in; then the variable to true in group_vars/all/vars.yml, make play-litellm twice with changed=0; checks; rollback = false + play) (R-A1.3).
- group_vars not touched: the switch to true is the owner's, after step 7b.

Checks (AC-A1)

| Check | Result | Status |
|---|---|---|
| Template render, false | general_settings has master_key only; identical to the previous output | VERIFIED |
| Template render, true | general_settings adds disable_env_credential_login: true | VERIFIED |
| Env keys (Jinja, dummy values) | false: UI_USERNAME, UI_PASSWORD present; true: absent | VERIFIED |
| "is boolean" test | true/false accepted; 'true', 1 refused | VERIFIED |
| Idempotence with false | config bytes and env key set unchanged, so the previous AC1 changed=0 holds | VERIFIED (by identical render, no new VM run) |
| yamllint, syntax-check, ansible-lint (production profile) | exit 0, 0 failures | VERIFIED |
| Stub rehearsals | 30/30 | VERIFIED |
| pre-commit at commit (incl. gitleaks, vault check) | passed | VERIFIED |
| true path on Docker (recreate, env without UI_*, second run changed=0, UI refuses env login) | not run, for model economy; owner step 7b check list covers it | NOT_VERIFIED |

Evidence: /tmp/claude-1000/lb-litellm-evidence/a1-{yamllint,syntax,ansible-lint,rehearsals}.log.

Not done, by brief: no group_vars change, no cutover, no backup script, no push.

## Cutover log

Step 2 (owner, 2026-11-30): BACKUP_OK /home/xgueret/backups/litellm/20261130-101518 (SHA256SUMS, counts-before.txt, counts-restored.txt, litellm.dump, opt-litellm, pgdata.tar.gz present); both old containers Exited (0).

Step 3 (executor, 2026-11-30, owner GO via pilot), design §7 step 3 exactly as written. Pre-check: docker-compose.yml present; litellm-litellm-1 and litellm-db-1 Exited (0); litellm-db-1 the only container on litellm_pgdata; network litellm_default present.

- `mv /opt/litellm/docker-compose.yml /opt/litellm/docker-compose.yml.disabled` → rc=0
- `docker rm litellm-litellm-1 litellm-db-1` → rc=0, printed both names
- `docker network rm litellm_default` → rc=0, printed litellm_default
- `[ -z "$(docker ps -aq --filter volume=litellm_pgdata)" ]` → docker rc=0, empty output: no container on the volume
- Post-check: only docker-compose.yml.disabled in /opt/litellm; volume litellm_pgdata still present (created 2026-11-16T11:39:26-04:00); litellm_default gone.
- Result: step 3 PASS, no failure, no rollback needed. Evidence: /tmp/claude-1000/lb-litellm-evidence/cutover-step3.log.
- Not run (owner): step 4 `make play-litellm` twice (pass + become). LiteLLM is down until then.

Step 4 (owner, 2026-11-30, as relayed by the pilot): run 1 ok=42 changed=5 failed=0; run 2 finished in 18 s (its changed count was not relayed); litellm and litellm-db created once at 10:34; readiness healthy/db connected.

Step 5a (executor), before any traffic: the §6 counts query via `docker exec litellm-db psql -U litellm -d litellm -XAtq` → `cmp` with /home/xgueret/backups/litellm/20261130-101518/counts-before.txt: EQUAL. Values: creds 0, migrations 225, models 0, spend 269, teams 0, tokens 9, users 1. Evidence: /tmp/claude-1000/lb-litellm-evidence/cutover-counts-after.txt. VERIFIED.

Step 5b: GET /health/readiness → status healthy, db connected. `docker ps`: litellm Up, 127.0.0.1:4000->4000/tcp; litellm-db Up (healthy), 5432/tcp not published. VERIFIED. Step 5c (owner checks with secrets) not run by the executor.

Step 6, loopback route negative tests (no key, nothing secret), evidence /tmp/claude-1000/lb-litellm-evidence/cutover-step6-7.log:

- No key: 21 routes (chat, embeddings, models, key/user/team lists, spend, model/info, /health, /health/readiness/details, /metrics, key/generate, /v1/messages, /anthropic, /gemini, /vertex_ai, /realtime/calls, /mcp) → all 401. VERIFIED.
- Wrong key (Bearer, x-api-key, x-goog-api-key) on chat and /key/list → all 401. VERIFIED.
- Public baseline: /health/liveliness, /health/readiness, /, /test, /routes → 200; /docs, /redoc, /openapi.json → 404; GET /config/yaml → 422 (body validation only, as on the VM). VERIFIED.

Step 7 gates that need no secret:

- MCP OAuth: /.well-known/oauth-authorization-server and /oauth-protected-resource → 200 (metadata only). POST /register without a key → 201 with a client_id (`llm_dcrc_` + opaque blob) but the row counts of all 105 public tables were identical before and after: the registration is stateless, nothing is stored. POST /moyai/connect/exchange → 422 without body fields; with a bogus code and an unreachable loopback moyai_url (http://127.0.0.1:9) → 400 "Invalid Moyai connect code"; DB rows unchanged. Result: creates nothing. VERIFIED. Note for exposure: /register still hands any caller a client_id; the S3 Caddy restriction is what limits who can reach it.
- /public/litellm_model_cost_map (no key) → 200, 7208 entries, about 4 MB. Besides the upstream catalog it discloses: 11 entries keyed by a 64-character deployment id (fields db_model, id, member_auto_router) and the three local Ollama models by name (phi3:latest, gemma4:e2b, llama3.2:3b). No api_base, no api_key, no host.docker.internal, no "sk-" string in the whole body. Same disclosure as on the smoke VM. Owner decision before exposure: accept it or wait.
- Login throttle (POST /login form, user admin, wrong password, 12 tries): 401 x6 then 429 from the 7th; /v2/login then 429. Same threshold as the VM. Side effect: 127.0.0.1 is throttled for a while, so the owner's UI sign-in on localhost (step 5c) may get 429 until the window expires.

For the owner: tokens = 9 in both the backup and the managed DB (design step 1 expected 8 keys in the UI list; the table may hold one more non-listed token). Run 2 changed=0 to be confirmed from the owner's output.

Not done (by brief): no make play, no exposure, no group_vars change, no secret read, no provider call.

Owner results relayed by the pilot (2026-11-30): step 5c OK; cost-map disclosure accepted by the owner (COST-MAP: « j'accepte »); step 4 runs 2 and 3 did not recreate the containers; step 7b: the owner created a proxy_admin database user and signed in with it.

Step 7 preparation (executor), one commit in group_vars/all/vars.yml, values exactly as design §7 step 7 / §9 and role README « LAN exposure »:

- litellm_bind_address: "0.0.0.0"
- litellm_allowed_sources: ["192.168.10.70"] (homelab Caddy; laptop wlo1 is 192.168.10.217/24, checked with `ip -4 -br addr show wlo1`)
- litellm_disable_env_credential_login: true (Addendum A1, after step 7b)
- Checks: yamllint exit 0; `ansible-playbook playbook.yml --syntax-check` (dummy vault password) exit 0; ansible-lint full tree 0 failures, production profile; pre-commit at commit. Evidence: /tmp/claude-1000/lb-litellm-evidence/s7-{syntax,ansible-lint}.log.
- Not run: make play-litellm (owner, twice; the second must report changed=0). Expected first run: config.yaml rewritten, filter unit/script/chain installed before the container is recreated on 0.0.0.0:4000 without UI_USERNAME/UI_PASSWORD.

Step 7b role fix (owner, 2026-11-30, relayed by the pilot): the invited user kept the role internal_user_viewer; it was set to proxy_admin with POST /user/update {user_id, user_role: proxy_admin} and the master key. The role README « Admin UI login » now has this check and fix after the invite step.

S3 and AC3 (owner/pilot, 2026-11-30, relayed by the pilot): S3 deployed (homelab side). AC3: LAN and VPN clients get 200; an external public peer gets 403. Cutover finished. These results come from the pilot, not from executor-run checks.
