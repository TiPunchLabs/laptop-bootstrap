# litellm

Run a **blank** [LiteLLM](https://docs.litellm.ai/) gateway and its Postgres on the
laptop as two plain Docker containers. Images pinned by digest, a minimal config,
startup secrets from the vault, loopback by default. Optionally published to the LAN for a
reverse proxy, behind the same DOCKER-USER source filter as `open_webui` and
`portainer` (role [`docker_port_filter`](../docker_port_filter/README.md)).

Managed with `community.docker` (`docker_network`, `docker_volume`,
`docker_container`). No compose file, no automatic update. The only systemd unit is
the LAN filter, installed only when the port leaves loopback.

The role provisions the gateway only: containers, network, volume, startup
secrets (DB connection, master key, salt key), `config.yaml`, readiness and the LAN
filter. It creates **no** model, alias, virtual key or application user, and
injects no provider key. That catalogue is managed through the management API
(Terraform, see [Terraform hand-off](#terraform-hand-off)); `store_model_in_db`
makes LiteLLM persist it in Postgres.

On this laptop the data lives in the volume `litellm_pgdata_v2`, created by the
2026-12 rebuild. The previous volume `litellm_pgdata` (compose-era data, old
virtual keys) stays detached and untouched for a rollback. History and the
compose takeover: `docs/missions/2026-11-28-litellm-local/design.md`; the blank
gateway: `docs/missions/2026-12-08-litellm-bare-gateway/`.

## What it runs

| Container | Image | Network | Published |
|---|---|---|---|
| `litellm` | `ghcr.io/berriai/litellm` | `litellm` | `litellm_bind_address:litellm_host_port` to container port 4000 (loopback by default) |
| `litellm-db` | `postgres` (alpine) | `litellm` | never |

Both use restart policy `unless-stopped`. The app reaches the DB by container name
on the user-defined bridge `litellm`, which has egress (models created later call
their providers). `host.docker.internal` maps to the host gateway, so a model
created later can reach Ollama on the laptop.

Images are referenced by digest (`name@sha256:...`), not by tag.
`community.docker` cannot resolve `name:tag@digest`, and a digest reference matches
the image the compose stack already pulled (no download at the cutover). The tag
(`litellm_version`, `litellm_db_version`) is kept for the role's asserts and for
humans; the run checks that the container really runs the pinned image.

`config.yaml` is rendered to `/etc/litellm/config.yaml` and holds no secret and no
model:

```yaml
general_settings:
  master_key: os.environ/LITELLM_MASTER_KEY
  store_model_in_db: true
  disable_env_credential_login: true   # only when litellm_disable_env_credential_login
```

`store_model_in_db: true` is the switch that makes `/model/new` (and the other model
write routes) persist models in Postgres; without it LiteLLM answers 500 ("Set
STORE_MODEL_IN_DB=True"). Source in the pinned v1.112.3 image:
`litellm/proxy/proxy_server.py:7299` reads `general_settings.store_model_in_db`,
`litellm/proxy/management_endpoints/model_management_endpoints.py:3120,3179` gate
`/model/new` on it (v1.109.1: lines 7195 and 2907, 2966). Credentials of DB-stored models are encrypted with
`LITELLM_SALT_KEY`.

Global settings of the previous config, and where they went:

| Setting | Decision | Reason |
|---|---|---|
| `model_list`, aliases, per-model params (`additional_drop_params`) | removed | catalogue: created through the API (Terraform) |
| provider keys (`ANTHROPIC/DEEPSEEK/GROQ_API_KEY` env) | removed | not needed to start; credentials go with the models, stored encrypted in the DB |
| `litellm_settings.drop_params`, `num_retries`, `request_timeout` | removed | model-call behaviour, not startup, security or operation; set per model (`litellm_params`) by Terraform if needed |
| `disable_env_credential_login` | kept (`true` here) | security: no shared env login to the UI. See [Admin UI login](#admin-ui-login) |
| API docs off (`NO_DOCS`, `NO_REDOC`, `NO_OPENAPI`) | kept | security: smaller public surface |
| `PROXY_BASE_URL` | kept (empty here) | operation, unchanged |

## Prerequisites

- Docker Engine: the role depends on the `docker` role (`meta/main.yml`), so
  `--tags litellm` installs or checks Docker first, then runs `litellm`.
- Host port `4000` free (`ss -ltn | grep 4000`), or used by the role's own
  `litellm` container.
- The vault entries below filled by the owner.

## Variables

| Variable | Default | Description |
|---|---|---|
| `litellm_image` | `ghcr.io/berriai/litellm` | LiteLLM image, without tag |
| `litellm_version` | `v1.112.3` | Release tag (`vX.Y.Z`), kept for asserts and docs |
| `litellm_image_digest` | `sha256:316c...` (see defaults) | Digest actually pulled and run. Must be `sha256:<64 hex>` |
| `litellm_db_image` | `postgres` | Postgres image, without tag |
| `litellm_db_version` | `16.16-alpine3.24` | Postgres tag. Its major must match the data directory |
| `litellm_db_image_digest` | `sha256:81e7...` (see defaults) | Postgres digest actually run |
| `litellm_container_name` | `litellm` | App container name |
| `litellm_db_container_name` | `litellm-db` | DB container name |
| `litellm_network_name` | `litellm` | User-defined bridge network |
| `litellm_db_volume_name` | `litellm-db` | Postgres data volume (this laptop: `litellm_pgdata_v2`). Created when absent, never recreated or removed |
| `litellm_db_name`, `litellm_db_user` | `litellm`, `litellm` | Database and role |
| `litellm_config_dir` | `/etc/litellm` | Directory of the rendered `config.yaml` |
| `litellm_bind_address` | `127.0.0.1` | Host IPv4 address the port is published on. Not `127.*`: LAN filter installed first |
| `litellm_host_port` | `4000` | Host port (container port 4000) |
| `litellm_allowed_sources` | `[]` | IPv4 addresses/CIDRs allowed to reach the port when it is not on loopback (required then) |
| `litellm_proxy_base_url` | `""` | Sets `PROXY_BASE_URL` only when non-empty (`http(s)://...`) |
| `litellm_master_key`, `litellm_salt_key`, `litellm_db_password`, `litellm_ui_username`, `litellm_ui_password` | empty (`admin` for the user name) | Secrets, vault aliases only, see [Secrets](#secrets) |
| `litellm_health_timeout` | `180` | Seconds the run waits for the DB health check and for `/health/readiness` |
| `litellm_disable_api_docs` | `true` | Sets `NO_DOCS`, `NO_REDOC`, `NO_OPENAPI`: no Swagger, ReDoc or OpenAPI schema |
| `litellm_disable_env_credential_login` | `false` | `true`: renders `general_settings.disable_env_credential_login: true` and stops passing `UI_USERNAME`/`UI_PASSWORD`. Only after [Admin UI login](#admin-ui-login) step 1 |

## Secrets

The role never holds a secret in the repository. On this laptop the variables are
aliases, defined in `group_vars/all/vars.yml`, of five keys in the encrypted
`group_vars/all/vault/main.yml`:

| Vault key | Alias |
|---|---|
| `vault_litellm_master_key` | `litellm_master_key` |
| `vault_litellm_salt_key` | `litellm_salt_key` |
| `vault_litellm_db_password` | `litellm_db_password` |
| `vault_litellm_ui_username` | `litellm_ui_username` |
| `vault_litellm_ui_password` | `litellm_ui_password` |

The UI user name and password are passed only when
`litellm_disable_env_credential_login` is `false`. The three provider entries
(`vault_litellm_anthropic_api_key`, `..._deepseek_...`, `..._groq_...`) stay in the
vault but are no longer read by the role.

Until the owner fills them the aliases are empty and the role **fails closed** at
its assert (`no_log`, values never shown). Rules enforced by the role:

- `litellm_master_key` must start with `sk-`. Without a master key LiteLLM runs
  with no authentication at all, so this assert is a security control.
- `litellm_salt_key`, `litellm_db_password`, `litellm_ui_username`,
  `litellm_ui_password` must be non-empty (the last two unless
  `litellm_disable_env_credential_login`).
- `LITELLM_SALT_KEY` must never change once credentials or models are stored in
  the database: it encrypts them. Not rotated on redeploy.
- On an existing volume, `litellm_db_password` must equal the Postgres role
  password set when the volume was initialised; `POSTGRES_PASSWORD` only
  initialises an empty data directory. The readiness probe at the end of the run
  proves it (`db: connected`).

LiteLLM has no `_FILE` variant: the secrets go through the container environment
and are visible to `docker inspect`, that is to root and the docker group on this
laptop. Accepted. Every task that sees them is `no_log`.

Owner procedure, summarised (full text and commands: design §5):

1. Work in a private terminal that is not a Herdr pane and not shared with any
   agent session. Agents never run it and never read its output.
2. `make vault-edit`, then in vim insert each value with a converter, never typed
   by hand, so a quote, `#`, `:` or backslash cannot break the YAML: one
   `:r !printf ... "$(pass show litellm/<entry> | head -n1 | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read().rstrip("\n")))')"`
   per key (`json.dumps` output is a valid YAML double-quoted scalar). Type the UI
   user name from `/opt/litellm/.envrc` yourself.
3. Check the eight key names without printing values (`ansible-vault view ... | python3 -c ... sorted(k for k in d if k.startswith("vault_litellm_"))`).
4. Confirm salt key and master key equality with `cmp <(pass show ...) <(ansible-vault view ...)`:
   only `SAME` or a difference offset is printed.

Rotation: change `pass`, redo the insertion for that key, `make play-litellm`.
The salt key is never rotated.

## Provisioning

```bash
make play-litellm   # = uv run --no-sync .venv/bin/ansible-playbook -i inventory.yml playbook.yml --tags litellm
```

The include in `roles/bootstrap/tasks/main.yml` is tagged `[litellm, never]`: an
untagged `make play` **skips** the role (kept from the compose takeover; removing
`never` is a separate decision). The run ends by waiting for `GET
/health/readiness` to answer 200 with `db: connected` (up to
`litellm_health_timeout`), then checks that the running container uses the pinned
image.

**Initial rebuild (once, 2026-12).** The first run after the change finds the
containers on the old volume `litellm_pgdata`. It creates `litellm_pgdata_v2`,
recreates `litellm-db` on it (Postgres initialises an empty database), recreates
`litellm` without the provider keys and restarts it so LiteLLM creates its schema.
`litellm_pgdata` is only detached: no task touches or removes it. Clients stop
working until Terraform recreates models and keys (see
[Behaviour changes](#behaviour-changes-2026-12)).

**Ordinary redeploy.** Every later `make play-litellm` reuses `litellm_pgdata_v2`
as is: nothing is purged, reset or rotated, and models, keys and users created
through the API stay. A second run of the same code reports `changed=0`. A changed
template or environment recreates or restarts the app container only.

## Checking the state

```bash
make litellm-check   # = bin/litellm-check.sh, needs docker access
```

It turns shell tracing off first (even under `bash -x` or an exported
`SHELLOPTS`), reads the master key from the running container into a shell variable
(never printed, given to curl through a file descriptor) and prints only
`name=value` lines: readiness status and `db` connected, `/model/info` without auth
(401/403 expected) and with auth (200), the counts of `/model/info`, `/v1/models`,
`/key/list` and `/user/list`, `store_model_in_db` in the container's
`/app/config.yaml`, the number of `*_API_KEY` variables in the container (0
expected), whether the container runs the pinned image, the Postgres volume in use,
the Postgres published port count (0), whether the app port leaves loopback and, if
so, the firewall unit state and the `LITELLM-INGRESS` rule count. No response body,
header, address or environment value is shown.

Fail-closed: a failed command, a missing DB mount or a response that does not parse
gives `error`/`missing`/`parse_error` and `RESULT=FAIL` (exit 1). The catalogue
counts must be measured; their value is informational. The filter chain needs root
(`sudo -n`): without it the line says `unavailable-needs-root` and the result is
`RESULT=INCOMPLETE` (exit 2), never `PASS`. Run `sudo bin/litellm-check.sh` for a
complete result. `--rollback` switches the two expectations of the previous
configuration (see below). Tests: `test/litellm/run-check-tests.sh`.

## Preflights

Before anything is started the run refuses, with nothing changed:

- Invalid settings: tag or digest format, bind address, port, allowed sources
  (non-empty when not on loopback), proxy base URL.
- Missing or malformed secrets (above).
- **Any other container on the Postgres volume**, running or stopped: two Postgres
  servers on one data directory corrupt it, and a stopped container with a restart
  policy comes back with Docker. The check is `docker ps --all --filter volume=...`
  and ignores only `litellm-db`.
- **A data directory from another Postgres major version**: `PG_VERSION` is read
  from the volume with a throwaway container (no network, read-only mount) and
  compared with the major of `litellm_db_version`. A fresh volume has no file and
  no check. Upgrading needs a dump/restore.

An existing volume is adopted as is (labels untouched), so the volume created by
compose keeps working for a rollback.

## Health and version checks

```bash
docker ps --filter name=litellm --format '{{.Names}} {{.Image}} {{.Status}} {{.Ports}}'
#   expect: litellm ...@sha256:... Up ... 127.0.0.1:4000->4000/tcp ; litellm-db ... (healthy)
curl -s http://127.0.0.1:4000/health/readiness     # {"status":"healthy","db":"connected",...}
docker inspect litellm --format '{{.HostConfig.RestartPolicy.Name}} {{.Config.Image}}'
make play-litellm                                  # second run: changed=0
```

`/health/readiness` carries no version (`v1.109.1`, `v1.112.3`), so the role proves the version
by comparing the running container's image id with the pinned image.

## Cutover from the /opt/litellm compose stack

Historical (done in 2026-11, before the blank-gateway rebuild); kept with its
scripts for reference. One-time takeover on this laptop. Everything here is **owner-run or runs on the
owner's go**: it needs `pass`, `sudo` and the real Docker. Each step has a stop
condition; full plan and recovery table: design §7.

0. Preconditions: role on the branch, lint, syntax-check and smoke replays green,
   vault filled and salt/master equality confirmed ([Secrets](#secrets)),
   `group_vars` on loopback.
1. Baseline (owner): `/v1/models` with the master key, one call per provider
   family (Anthropic, DeepSeek, Groq, Ollama) with a virtual key, UI login at
   `http://localhost:4000/ui`, key list shows 8 keys.
2. `bin/litellm-cutover-backup.sh`. Stop unless it prints `BACKUP_OK <dir>`. Both
   old containers are then stopped on purpose.
3. Neutralise compose before the managed DB starts:
   ```bash
   mv /opt/litellm/docker-compose.yml /opt/litellm/docker-compose.yml.disabled
   docker rm litellm-litellm-1 litellm-db-1 && docker network rm litellm_default
   [ -z "$(docker ps -aq --filter volume=litellm_pgdata)" ]   # no container left on the volume
   ```
   No `docker compose down` (needs the direnv env, and `-v` would delete the volume).
   A partial failure here is not repaired by hand: run the rollback below.
4. `make play-litellm`, then again: the second run must report `changed=0`.
5. After-checks, in this order. A green role run is **not** enough: readiness
   proves the DB connection, not the schema or the data. Owner gates:
   - row counts from the backup (`counts-before.txt`) compared with `litellm-db`
     **before any traffic** (design §6 counts query, `cmp`);
   - readiness `db: connected`;
   - salt and master key equality confirmed (design §5, private terminal);
   - the step 1 checks again: 8 keys, a virtual key authenticates, one call per
     provider family (Ollama is called from the managed container), UI login.
   Keep the maintenance window exclusive until handover: nothing else may start a
   DB on `litellm_pgdata`.
6. Route negative tests on loopback (design §8.2, §8.3): every non-public route
   answers 401/403 without a key, `/docs`, `/redoc`, `/openapi.json` answer 404
   (`/` answers the static `"LiteLLM: RUNNING"`).
7. Gates before any LAN exposure (design §8.3, not covered by the S2 smoke):
   - MCP OAuth `/register` and `/moyai/connect/exchange` without a key create
     nothing;
   - review `/public/litellm_model_cost_map`: on the smoke VM it listed the
     deployment ids and the Ollama model names (no key); the owner accepts this
     disclosure or the exposure waits;
   - measure the login throttle (smoke VM: 429 from the 7th wrong password).

   7b. Switch the Admin UI to a database admin: [Admin UI login](#admin-ui-login).
8. Exposure: see [LAN exposure](#lan-exposure), then the filter checks and a
   timeout test from another LAN host. The homelab side (Caddy LAN/VPN
   restriction, external-source 403 test with the logged peer address) is S3 and
   gates `litellm.internal` (design §9.3).

Any failure from step 3 on: stop and run the rollback.

## Rollback

```bash
bin/litellm-rollback.sh   # owner-run: docker compose needs pass through direnv
```

Returns to the `/opt/litellm` compose stack from whatever state it finds, so it is
safe at any point after `BACKUP_OK` and can be run again. It removes the managed
`litellm` and `litellm-db` containers that exist (app first), refuses an unknown
running container on the volume, restores the compose file name (or stops if both
`docker-compose.yml` and `.disabled` exist and differ, or neither exists), runs
`docker compose up -d` via direnv and checks Postgres readiness and
`"db":"connected"` with bounded waits. It prints `ROLLBACK_OK ...` only after every
check, otherwise `ROLLBACK_FAILED: <cause>` followed by an `OWNER ACTION` line. A
Docker error is never read as "container absent".

If the data itself is damaged, use the restore paths below, then start compose on
the restored volume. Compose files, `/opt/litellm` and the backups stay until the
owner decides.

## Backup and restore

`bin/litellm-cutover-backup.sh` is the hard gate of the cutover. It stops the app,
records row counts, dumps the database and proves the dump by restoring it into a
throwaway Postgres (no network, no volume), stops the DB, archives the volume cold,
copies `/opt/litellm` and writes `SHA256SUMS`, into
`~/backups/litellm/<timestamp>/` (mode 0700). Any failure aborts, removes nothing
and restarts the original stack, verified, or prints `automatic recovery FAILED`
and the owner action.

The directory holds hashed keys, spend logs and the DB role password hash: **treat
it as a secret** (not synced, not committed).

Restore paths (design §6): the cold archive `pgdata.tar.gz` into a new volume
`litellm_pgdata_restore`, or the logical dump `litellm.dump` with `pg_restore` into
an empty database on a new volume, then compare row counts with `counts-before.txt`
before pointing `litellm_db_volume_name` (or the compose volume) at it. No LiteLLM
process may run against the target before the counts match.

## LAN exposure

For `https://litellm.internal` (homelab Caddy `192.168.10.70`), once the loopback
cutover is verified, set in `group_vars/all/vars.yml`:

```yaml
litellm_bind_address: "0.0.0.0"          # IPv4 only, every interface
litellm_allowed_sources: ["192.168.10.70"]
```

Then `make play-litellm` twice. The role installs the filter **before** the port is
published (shared role [`docker_port_filter`](../docker_port_filter/README.md),
see the [`open_webui` README](../open_webui/README.md#how-the-filter-works)):
chain `LITELLM-INGRESS` in `DOCKER-USER`, boot unit `litellm-firewall.service`
running `/usr/local/sbin/litellm-firewall` before Docker (fail closed). The filter
is independent from the Open WebUI and Portainer ones. Same warnings: never
`systemctl stop|restart litellm-firewall` while Docker runs; rerun
`sudo /usr/local/sbin/litellm-firewall` instead.

Verify:

```bash
sudo iptables -S DOCKER-USER; sudo iptables -v -n -L LITELLM-INGRESS
systemctl is-enabled litellm-firewall.service            # enabled
ssh dns-71 curl -m 5 http://192.168.10.217:4000/         # other LAN host: timeout
```

The filter sees Caddy's address for every proxied request, so it cannot tell LAN
from Internet clients. That distinction is made in the homelab Caddy, which
restricts `litellm.internal` to the LAN and VPN sources (design §9, step S3,
separate repository). Postgres is never published.

Back to loopback: remove the two lines, `make play-litellm`; the container is
recreated on `127.0.0.1:4000` first, then the unit, script, hook and chain are
removed. Emergency: `docker stop litellm`.

### Admin UI login

On the blank database of the 2026-12 rebuild no `proxy_admin` user exists. With
`litellm_disable_env_credential_login: true` (this laptop) the UI therefore has no
working sign-in until one is created through the API with the master key: see
[Restore the admin on a blank database (invitation)](#restore-the-admin-on-a-blank-database-invitation).
The API is never affected.
Temporary alternative: set the variable to `false` for env login (step 2 below in
reverse), then back. Measured on v1.112.3 (smoke VM, mission 2026-12-08): the fresh
database has 0 users; env sign-in (`POST /login`) answers 401 while disabled and 303
(signed in) once enabled; that first env sign-in creates a `proxy_admin` user row;
setting the variable back removes `UI_*` from the container and sign-in answers 401
again.

#### Restore the admin on a blank database (invitation)

Used on this laptop on 2026-12-08 (v1.112.3, mission 2026-12-08-litellm-admin-user)
with env login disabled. Run on the laptop, by someone in the `docker` group. The
master key is read from the running container into a variable and passed to curl
through a file descriptor, never on a command line. No command prints the key, a
token or the invitation id, except the last one, which prints the link the owner
opens.

Why it takes a temporary key: `/invitation/new` stores its creator in
`LiteLLM_InvitationLink.created_by`, a foreign key to the user table. Called with
the master key, the creator is `default_user_id` (`LITELLM_PROXY_ADMIN_NAME`), a row
that only an env UI sign-in creates. On a blank database the call therefore answers
400 `User id does not exist in 'LiteLLM_UserTable'`
(`LiteLLM_InvitationLink_created_by_fkey`), although the invited user exists. The
invitation is created with a short-lived key owned by the new admin instead, so the
creator is the admin itself, and that key is deleted right after.

> ⚠️ **Warning**: that temporary key carries the admin's rights. In LiteLLM a key
> with `"models": []` may call **all** models, and `"max_budget": 0` limits spend,
> not model access. The block therefore requires the gateway to have **no model**
> (`/model/info` count 0, the blank database case) and stops otherwise. It deletes
> the key as soon as the invitation exists and checks that the key count is back to
> its starting value. The 10-minute expiry is only the fallback if deletion fails.

The block runs in a subshell: paste it whole, and a failure ends the subshell, not
your terminal. Every request checks the transfer, the HTTP status and the JSON (field
present, of the right type, not null) before the next step. The master key, the
temporary key and the request bodies go to curl and Python through file descriptors
and stdin, never as command arguments. The temporary key gets a unique alias per run
and is marked pending before `/key/generate`: on any exit, even when that call's
answer is lost or malformed, the block deletes the key (by value, or by alias when
the value is unknown). Deletion counts as confirmed only when the delete answer is
valid, no key has the alias any more and the key count is back to its start value.
The link is printed only after that, and after the role check. If a previous attempt
stopped after step 1, set `ADMIN` to the `user_id` it printed: step 1 is skipped (the
e-mail is already taken).

```bash
(
set +x; set -uo pipefail; umask 077
EMAIL='<owner e-mail>'
ADMIN=''   # empty: create the user; a user_id: reuse it after a failed run
U=http://127.0.0.1:4000 ALIAS="tmp-admin-invite-$(date -u +%Y%m%dT%H%M%SZ)-$RANDOM"
TK='' INV='' PENDING=''
stop() { echo "STOP: $*" >&2; exit 1; }
api() { # api <bearer> <method> <path> [json]: body in $BODY, status in $CODE; 1 on transfer error
  local r
  r=$(curl -sS -m 15 -w '\n%{http_code}' -X "$2" \
        -H @<(printf 'Authorization: Bearer %s\n' "$1") -H 'Content-Type: application/json' \
        ${4:+--data-binary @-} "$U$3" <<<"${4:-}") || { CODE=000; BODY=; return 1; }
  CODE=${r##*$'\n'}; BODY=${r%$'\n'*}
}
# Strict JSON reads of $BODY: a missing field, null or wrong type fails (exit 1, nothing printed).
js() { python3 -I -c "import json,sys
d=json.load(sys.stdin); v=$1
if not isinstance(v, str) or not v: sys.exit(1)
print(v)" <<<"$BODY" 2>/dev/null; }                    # non-empty string
jn() { python3 -I -c "import json,sys
d=json.load(sys.stdin); v=$1
if not isinstance(v, list): sys.exit(1)
print(len(v))" <<<"$BODY" 2>/dev/null; }                # length of a list
ok() { [ "$CODE" = 200 ] || stop "$1: HTTP $CODE"; }   # call right after api
key_count() { api "$MK" GET "/key/list${1:-}" && [ "$CODE" = 200 ] && jn "d['keys']"; }
cleanup() { # delete the temporary key; confirmed only by a valid answer, alias gone, count back
  [ -n "$PENDING" ] || return 0
  local i body
  for i in 1 2 3; do
    if [ -n "$TK" ]; then   # key known: delete it, the answer must list one deleted key
      body=$(python3 -I -c 'import json,sys; print(json.dumps({"keys": [sys.stdin.read().strip()]}))' <<<"$TK")
      api "$MK" POST /key/delete "$body" && [ "$CODE" = 200 ] && [ "$(jn "d['deleted_keys']")" = 1 ] \
        && [ "$(key_count "?key_alias=$ALIAS")" = 0 ] && [ "$(key_count)" = "$KEYS0" ] \
        && { TK=; PENDING=; echo "key_delete=200 keys_back_to=$KEYS0"; return 0; }
    else                    # /key/generate outcome unknown: delete by alias, then the alias must be gone
      api "$MK" POST /key/delete "{\"key_aliases\":[\"$ALIAS\"]}"
      [ "$(key_count "?key_alias=$ALIAS")" = 0 ] && [ "$(key_count)" = "$KEYS0" ] \
        && { PENDING=; echo "no temporary key left (alias $ALIAS)" >&2; return 0; }
    fi
    sleep 2
  done
  echo "STOP: deletion of temporary key '$ALIAS' NOT confirmed; it expires by itself 10 min after creation." >&2
  echo "Check and delete it with the master key: GET /key/list?key_alias=$ALIAS, POST /key/delete {\"key_aliases\": [\"$ALIAS\"]}. No link printed." >&2
  return 1
}
trap 'cleanup >/dev/null || :' EXIT   # failure paths: still delete the key

MK=$(docker exec litellm printenv LITELLM_MASTER_KEY) && [ -n "$MK" ] || stop "master key not read"
api "$MK" GET /model/info || stop "/model/info: transfer"; ok /model/info
[ "$(jn "d['data']")" = 0 ] || stop "models exist (or bad answer): a models [] key would reach them all"
KEYS0=$(key_count) && [[ $KEYS0 =~ ^[0-9]+$ ]] || stop "/key/list: no count"

# 1. The admin user, without the key /user/new creates by default.
if [ -z "$ADMIN" ]; then
  body=$(python3 -I -c 'import json,sys; print(json.dumps({"user_email": sys.stdin.read().strip(),
    "user_role": "proxy_admin", "auto_create_key": False, "send_invite_email": False}))' <<<"$EMAIL")
  api "$MK" POST /user/new "$body" || stop "/user/new: transfer"; ok /user/new
  ADMIN=$(js "d['user_id']") || stop "/user/new: no user_id"
fi
echo "user_id=$ADMIN"

# 2. Temporary key owned by that user, unique alias: no budget, 10-minute fallback expiry,
#    deleted in step 4. PENDING first: whatever /key/generate answers, the exit cleans up.
PENDING=1
api "$MK" POST /key/generate "{\"user_id\":\"$ADMIN\",\"models\":[],\"max_budget\":0,\"duration\":\"10m\",\"key_alias\":\"$ALIAS\"}" \
  || stop "/key/generate: transfer"; ok /key/generate
TK=$(js "d['key']") || stop "/key/generate: no key in the answer"

# 3. The invitation, created by the admin itself (valid 7 days, single use).
api "$TK" POST /invitation/new "{\"user_id\":\"$ADMIN\"}" || stop "/invitation/new: transfer"
ok /invitation/new
INV=$(js "d['id']") || stop "/invitation/new: no id"

# 4. Delete the temporary key (confirmed), then check the role.
cleanup || { trap - EXIT; exit 1; }
api "$MK" GET "/user/info?user_id=$ADMIN" || stop "/user/info: transfer"; ok /user/info
[ "$(js "d['user_info']['user_role']")" = proxy_admin ] || stop "role is not proxy_admin"
[ "$(jn "d.get('keys') or []")" = 0 ] || stop "the admin still owns a key"
echo "role=proxy_admin admin_keys=0"
MK=

# 5. The link for the owner (the only secret printed: it lets its holder set the password).
echo "$U/ui/onboarding?invitation_id=$INV"
)
```

Expected: `user_id=…`, `key_delete=200 keys_back_to=<starting count>`,
`role=proxy_admin admin_keys=0`, then the link, exit 0. Any `STOP:` line exits
non-zero without a link. `no temporary key left` after a STOP means the pending key
was deleted by alias, or was never created. `deletion … NOT confirmed` means the
key may still exist: check and delete it by alias with the commands printed (it
also expires 10 minutes after creation), then rerun with `ADMIN` set. Then:

- The owner opens the link, sets a password (LiteLLM checks its policy), and signs
  in with the e-mail as user name. The link stops working once used or after 7 days;
  a new one is made by running the block again with `ADMIN` set to the same `user_id`.
- Role check, as for an invite from the UI (step 1 below): Internal Users must show
  `proxy_admin`, not `internal_user_viewer` (seen on 2026-11-30 with the UI invite).
  Fix with `/user/update` as in step 1. The admin pages (Models, Keys, Internal
  Users, Settings) must be available after sign-in.
- `make litellm-check`: `user_list_count=1`, `key_list_count=0`, models unchanged,
  `RESULT=PASS`. `litellm_disable_env_credential_login` stays `true`.

By default the UI accepts the shared environment credentials
(`UI_USERNAME`/`UI_PASSWORD` from the vault). LiteLLM flags this as Critical in
"Deployment health". The switch to a database admin is done after the cutover
(step 7b), before S3. Order matters: enabling the setting first locks everyone
out of the UI.

1. Owner, in the UI signed in with the environment credentials: Internal Users,
   Invite User, role `proxy_admin`, your e-mail. Open the invitation link, set
   your own password, sign out, sign in with that account. Stop unless that
   sign-in works.
   Then check the new user's role in the Internal Users list: it must be
   `proxy_admin`. If it shows `internal_user_viewer` (seen on 2026-11-30: the
   invite kept the viewer role), set it with the master key, without printing it:

   ```bash
   read -rs -p 'master key: ' MK; echo
   curl -s -X POST http://127.0.0.1:4000/user/update \
     -H "Authorization: Bearer $MK" -H 'Content-Type: application/json' \
     -d '{"user_id": "<user_id from Internal Users>", "user_role": "proxy_admin"}'; unset MK
   ```

   Sign out and in again, and confirm the admin pages are available.
2. Set `litellm_disable_env_credential_login: true` in `group_vars/all/vars.yml`
   (own commit; the vault keys stay, unused).
3. `make play-litellm`, then again: the second run must report `changed=0`. The
   first run rewrites `/etc/litellm/config.yaml` and recreates the container
   without `UI_USERNAME`/`UI_PASSWORD`.
4. Checks: `docker exec litellm env | grep -c '^UI_'` gives `0` (count only, no
   value printed); `grep disable_env_credential_login /etc/litellm/config.yaml`
   shows `true`; sign-in with the environment credentials is refused, the
   database admin works; the Critical warning is gone from Deployment health.

Rollback: set the variable back to `false`, `make play-litellm`. Environment
login comes back (config key removed, `UI_*` passed again). The API with the
master key is never affected, so a UI lockout is recovered the same way.

### API docs disabled

With `litellm_disable_api_docs: true` (default) the container gets `NO_DOCS`,
`NO_REDOC` and `NO_OPENAPI`, so `/docs`, `/redoc` and `/openapi.json` answer 404.
Some routes stay public by design (health probes, login, UI settings, `/routes`);
the inventory is in design §8.2.

## Rollback to the previous volume

The 2026-12 rebuild leaves `litellm_pgdata` (old virtual keys, users, spend)
detached. To go back to the previous gateway (old models, provider keys, volume
and LiteLLM v1.109.1), revert the change in a **separate worktree** and keep the
check tooling. The main checkout is never used for the revert: it may hold local
changes (here, in `roles/litellm/tasks/main.yml`) on which `git revert` stops.

1. Revert, in a separate worktree from `origin/main` (owner):

   ```bash
   cd ~/Workspace/02-infrastructure/local/laptop-bootstrap
   git fetch origin
   git worktree add -b revert/litellm-bare-gateway ../laptop-bootstrap-rollback origin/main
   cd ../laptop-bootstrap-rollback
   uv sync --frozen --python 3.12          # the shared pre-commit hooks run .venv/bin tools
   git revert --no-commit -m 1 <merge commit of the blank-gateway PR>
   git restore --source=HEAD --staged --worktree -- bin/litellm-check.sh Makefile
   git commit -m "revert(litellm): back to the previous gateway, keep litellm-check"
   git push -u origin revert/litellm-bare-gateway
   ```

   Open the PR from that branch and merge it. The revert brings back
   `litellm_model_list`, `litellm_settings`, `litellm_provider_env`,
   `litellm_db_volume_name: litellm_pgdata` and the v1.109.1 pin (the three provider
   vault entries are still there); `git restore` keeps `bin/litellm-check.sh` and the
   `litellm-check` target.

2. Bring the main checkout up to date, apply and check (owner):

   ```bash
   cd ~/Workspace/02-infrastructure/local/laptop-bootstrap
   git switch main
   git pull --ff-only --autostash          # local changes set aside and reapplied
   make play-litellm                       # litellm-db recreated on litellm_pgdata
   sudo bin/litellm-check.sh --rollback    # store_model_in_db=false, provider keys present
   git worktree remove ../laptop-bootstrap-rollback
   ```

`--rollback` expects the previous configuration; `RESULT=PASS` with
`db_volume=litellm_pgdata` and the old model and key counts confirms it. The
preflights check that no other container uses `litellm_pgdata` and that its
Postgres major is 16. `litellm_pgdata_v2` is then detached in turn and kept.

These commands were rehearsed as written (mission 2026-12-08, correction cycle 2):
in a scratch clone holding the owner's two local changes, with the repository's
pre-commit hooks installed (only the home directory in the two `cd` lines and the
merge commit id differ; the PR merge was simulated). The tree of the updated main
checkout was then played on the smoke VM with the host-venv driver (the VM
equivalent of `make play-litellm`) and `bin/litellm-check.sh --rollback`, run as
root, gave `RESULT=PASS` (old key and 11 models back).
Removing either volume is a manual owner decision (`docker volume rm`), never done
by the role.

## Terraform hand-off

What the next mission (models, aliases, virtual keys, app rights) can rely on:

| Item | Value |
|---|---|
| LiteLLM version | `litellm_version` + `litellm_image_digest` in `defaults/main.yml`; the run asserts the container runs that digest |
| Local endpoint | `http://127.0.0.1:4000` on the laptop (host port `litellm_host_port`; reachable on loopback even with the LAN bind) |
| Auth | `Authorization: Bearer <master key>`; master key = vault `vault_litellm_master_key` (primary copy in `pass`). Never printed by the role |
| Model storage | `general_settings.store_model_in_db: true`: `/model/new`, `/model/update`, `/model/delete` persist in Postgres (`litellm_pgdata_v2`), credentials encrypted with the salt key |
| Readiness gate | `make play-litellm` succeeded, then `sudo bin/litellm-check.sh` → `RESULT=PASS` (`make litellm-check` without root: `INCOMPLETE`) |
| Starting state | 0 models, 0 virtual keys, 0 users (`/user/list`), no provider key in the environment |
| Not managed by Ansible | everything created through the API; a `make play-litellm` never touches it |

Two sources of truth must not coexist: do not put models back in `config.yaml`.

## Behaviour changes (2026-12)

- The 11 models, their aliases and per-model params are gone after the rebuild,
  so every client fails until Terraform recreates them.
- Old virtual keys stop working (they live in the detached `litellm_pgdata`). The
  master key is unchanged.
- Provider keys are no longer injected into the container; a model needs its own
  credential when created through the API.
- `drop_params`, `num_retries` and `request_timeout` no longer apply globally.
- Admin UI: no database admin exists in the new database and env login stays
  disabled, so nobody can sign in to the UI until a `proxy_admin` user is created
  through the API ([Admin UI login](#admin-ui-login)).

## Tests

```bash
test/litellm/run-rehearsals.sh   # one line per case, exit 1 if any case fails
test/litellm/run-check-tests.sh  # bin/litellm-check.sh: failure paths, tracing (synthetic key)
make litellm-check               # live gateway, filtered (see Checking the state)
```

29 control-flow cases of `bin/litellm-cutover-backup.sh` and
`bin/litellm-rollback.sh` with test doubles for `docker`, `curl`, `direnv`, `cp`,
`sha256sum`, `sleep` and `pgrep` (`test/litellm/bin`). They prove the scripts'
decisions, not Docker semantics: the smoke VM (`test/smoke/`, with dummy
`vault_litellm_*` values) and the owner's real run cover that. They never touch
Docker, `/opt/litellm` or `~/backups`.

## Updating

1. Back up first (`bin/litellm-cutover-backup.sh` only fits the compose stack:
   for a managed stack stop `litellm`, then archive the volume as in the Portainer
   README, keeping the archive secret).
2. Read the release notes between the two versions.
3. Bump the tag **and** the digest together (`litellm_version` with
   `litellm_image_digest`, or `litellm_db_version` with `litellm_db_image_digest`),
   in the role default through a PR or in `group_vars/all/vars.yml` for this laptop.
   A tag without its digest changes nothing; the asserts reject a malformed value.
4. Postgres: keep the same major, or do a dump/restore into a new volume (the
   preflight refuses a mismatched data directory).
5. `make play-litellm` (pulls the digest, recreates the container, waits for
   readiness), and again for `changed=0`. Remove the old image with
   `docker image rm <image>@<old digest>`.

No Watchtower, `pull: missing`: nothing changes until the pins change.

## Removal

Not automated. Stop and remove the containers (`docker rm -f litellm litellm-db`);
the data stays in the volume (`litellm_pgdata_v2` here, plus the detached
`litellm_pgdata`) until the owner decides, and
the network `litellm` can be removed once unused. Set the bind address back to
loopback and run `make play-litellm` first if the LAN filter is installed: a
loopback run removes the filter, unit, script, hook and chain.
