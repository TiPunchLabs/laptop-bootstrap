# litellm

Run the [LiteLLM](https://docs.litellm.ai/) proxy and its Postgres on the laptop as
two plain Docker containers, replacing the hand-run compose stack in
`/opt/litellm`. Images pinned by digest, config rendered from variables, secrets
from the vault, loopback by default. Optionally published to the LAN for a
reverse proxy, behind the same DOCKER-USER source filter as `open_webui` and
`portainer` (role [`docker_port_filter`](../docker_port_filter/README.md)).

Managed with `community.docker` (`docker_network`, `docker_volume`,
`docker_container`). No compose file, no automatic update. The only systemd unit is
the LAN filter, installed only when the port leaves loopback.

On this laptop the role **adopts** the existing Postgres volume `litellm_pgdata`
(same images as the compose stack, no data migration). Design and decisions:
`docs/missions/2026-11-28-litellm-local/design.md`.

## What it runs

| Container | Image | Network | Published |
|---|---|---|---|
| `litellm` | `ghcr.io/berriai/litellm` | `litellm` | `litellm_bind_address:litellm_host_port` to container port 4000 (loopback by default) |
| `litellm-db` | `postgres` (alpine) | `litellm` | never |

Both use restart policy `unless-stopped`. The app reaches the DB by container name
on the user-defined bridge `litellm`, which has egress (the app calls the model
providers). `host.docker.internal` maps to the host gateway so models can reach
Ollama on the laptop.

Images are referenced by digest (`name@sha256:...`), not by tag.
`community.docker` cannot resolve `name:tag@digest`, and a digest reference matches
the image the compose stack already pulled (no download at the cutover). The tag
(`litellm_version`, `litellm_db_version`) is kept for the role's asserts and for
humans; the run checks that the container really runs the pinned image.

`config.yaml` is rendered to `/etc/litellm/config.yaml` from `litellm_model_list`
and `litellm_settings`. It holds no secret: provider keys are
`os.environ/<NAME>` references, resolved from the container environment.

## Prerequisites

- Docker Engine: the role depends on the `docker` role (`meta/main.yml`), so
  `--tags litellm` installs or checks Docker first, then runs `litellm`.
- Host port `4000` free (`ss -ltn | grep 4000`); on this laptop the old compose
  stack must be neutralised first (see [Cutover](#cutover-from-the-optlitellm-compose-stack)).
- The eight vault entries below filled by the owner.

## Variables

| Variable | Default | Description |
|---|---|---|
| `litellm_image` | `ghcr.io/berriai/litellm` | LiteLLM image, without tag |
| `litellm_version` | `v1.109.1` | Release tag (`vX.Y.Z`), kept for asserts and docs |
| `litellm_image_digest` | `sha256:1117...` (see defaults) | Digest actually pulled and run. Must be `sha256:<64 hex>` |
| `litellm_db_image` | `postgres` | Postgres image, without tag |
| `litellm_db_version` | `16.16-alpine3.24` | Postgres tag. Its major must match the data directory |
| `litellm_db_image_digest` | `sha256:81e7...` (see defaults) | Postgres digest actually run |
| `litellm_container_name` | `litellm` | App container name |
| `litellm_db_container_name` | `litellm-db` | DB container name |
| `litellm_network_name` | `litellm` | User-defined bridge network |
| `litellm_db_volume_name` | `litellm-db` | Postgres data volume (this laptop: `litellm_pgdata`, adopted as is) |
| `litellm_db_name`, `litellm_db_user` | `litellm`, `litellm` | Database and role |
| `litellm_config_dir` | `/etc/litellm` | Directory of the rendered `config.yaml` |
| `litellm_model_list` | `[]` | `model_list` of `config.yaml` (this laptop: `group_vars/all/vars.yml`) |
| `litellm_settings` | `{}` | `litellm_settings` of `config.yaml` |
| `litellm_bind_address` | `127.0.0.1` | Host IPv4 address the port is published on. Not `127.*`: LAN filter installed first |
| `litellm_host_port` | `4000` | Host port (container port 4000) |
| `litellm_allowed_sources` | `[]` | IPv4 addresses/CIDRs allowed to reach the port when it is not on loopback (required then) |
| `litellm_proxy_base_url` | `""` | Sets `PROXY_BASE_URL` only when non-empty (`http(s)://...`) |
| `litellm_master_key`, `litellm_salt_key`, `litellm_db_password`, `litellm_ui_username`, `litellm_ui_password` | empty (`admin` for the user name) | Secrets, vault aliases only, see [Secrets](#secrets) |
| `litellm_provider_env` | `{}` | Environment name to value for provider keys (`ANTHROPIC_API_KEY`, ...), vault only |
| `litellm_health_timeout` | `180` | Seconds the run waits for the DB health check and for `/health/readiness` |
| `litellm_disable_api_docs` | `true` | Sets `NO_DOCS`, `NO_REDOC`, `NO_OPENAPI`: no Swagger, ReDoc or OpenAPI schema |
| `litellm_disable_env_credential_login` | `false` | `true`: renders `general_settings.disable_env_credential_login: true` and stops passing `UI_USERNAME`/`UI_PASSWORD`. Only after [Admin UI login](#admin-ui-login) step 1 |

## Secrets

The role never holds a secret in the repository. On this laptop the variables are
aliases, defined in `group_vars/all/vars.yml`, of eight keys in the encrypted
`group_vars/all/vault/main.yml`:

| Vault key | Alias |
|---|---|
| `vault_litellm_master_key` | `litellm_master_key` |
| `vault_litellm_salt_key` | `litellm_salt_key` |
| `vault_litellm_db_password` | `litellm_db_password` |
| `vault_litellm_ui_username` | `litellm_ui_username` |
| `vault_litellm_ui_password` | `litellm_ui_password` |
| `vault_litellm_anthropic_api_key` | `litellm_provider_env.ANTHROPIC_API_KEY` |
| `vault_litellm_deepseek_api_key` | `litellm_provider_env.DEEPSEEK_API_KEY` |
| `vault_litellm_groq_api_key` | `litellm_provider_env.GROQ_API_KEY` |

Until the owner fills them the aliases are empty and the role **fails closed** at
its assert (`no_log`, values never shown). Rules enforced by the role:

- `litellm_master_key` must start with `sk-`. Without a master key LiteLLM runs
  with no authentication at all, so this assert is a security control.
- `litellm_salt_key`, `litellm_db_password`, `litellm_ui_username`,
  `litellm_ui_password` must be non-empty; `litellm_provider_env` values must be
  strings.
- `LITELLM_SALT_KEY` must never change once credentials or models are stored: it
  must stay byte-identical to the value used by the compose stack (pass entry
  `litellm/salt_key`). The master key is kept identical too, because clients use it.
- On an adopted volume, `litellm_db_password` must equal the existing Postgres role
  password; `POSTGRES_PASSWORD` only initialises an empty data directory. The
  readiness probe at the end of the run proves it (`db: connected`).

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

## Running

```bash
make play-litellm   # = uv run --no-sync .venv/bin/ansible-playbook -i inventory.yml playbook.yml --tags litellm
```

The include in `roles/bootstrap/tasks/main.yml` is tagged `[litellm, never]`: an
untagged `make play` **skips** the role. Reason: the vault secrets are filled by
the owner and the role fails closed while they are empty, which would break every
full run. Remove `never` after the cutover is verified to include it in full runs.

The run ends by waiting for `GET /health/readiness` to answer 200 with
`db: connected` (up to `litellm_health_timeout`), then checks that the running
container uses the pinned image. A second run reports `changed=0`.

## Preflights

Before anything is started the run refuses, with nothing changed:

- Invalid settings: tag or digest format, bind address, port, allowed sources
  (non-empty when not on loopback), model list, proxy base URL.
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

`/health/readiness` carries no version in `v1.109.1`, so the role proves the version
by comparing the running container's image id with the pinned image.

## Cutover from the /opt/litellm compose stack

One-time takeover on this laptop. Everything here is **owner-run or runs on the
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

## Tests

```bash
test/litellm/run-rehearsals.sh   # one line per case, exit 1 if any case fails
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
the data stays in the volume (`litellm_pgdata` here) until the owner decides, and
the network `litellm` can be removed once unused. Set the bind address back to
loopback and run `make play-litellm` first if the LAN filter is installed: a
loopback run removes the filter, unit, script, hook and chain.
