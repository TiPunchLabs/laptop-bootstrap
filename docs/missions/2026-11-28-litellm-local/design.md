# Design — 2026-11-28-litellm-local (S1)

Step S1 of `mission.md`: analysis and design only. Nothing on the running system
was changed, no Ansible run targeted the host, no secret value was read or written.
Every value below that looks like a credential is a variable name, never a value.

## 1. Sources read

- Reference pattern: `~/Workspace/03-second-brain/_inbox/guide-laptop-service-homelab-proxy.md`.
- Roles: `roles/portainer/`, `roles/open_webui/`, `roles/docker_port_filter/`,
  `roles/bootstrap/tasks/main.yml:137-153`, `Makefile:38,48-60`,
  `group_vars/all/vars.yml:17,23-25,34-35`, `test/smoke/Vagrantfile:15,65`,
  `.github/workflows/ci.yml:32-42`, `bin/open-webui-volume.sh`.
- Existing deployment `/opt/litellm/` (redacted read) and the two running containers
  (`docker inspect -f` templates only, env var names only).
- Homelab (read-only, main checkout untouched): `docs/superpowers/plans/2026-11-24-litellm-lxc.md`
  (untracked proposal), `caddy/ansible/group_vars/caddy/all/main.yml`,
  `caddy/ansible/roles/caddy/templates/Caddyfile.j2`,
  `pihole/ansible/group_vars/pihole/all/main.yml`, `docs/adr/caddy.md`.
- LiteLLM docs via context7 (`/websites/litellm_ai`): salt key, health probes, UI login.
- Revision 2 (2026-11-29): `review-2.md`, `correction-brief-2.md`, owner decision S1-CAP;
  LiteLLM `/config/yaml` handler and `ConfigYAML` model in the extract; homelab
  `caddy/ansible/roles/caddy/tasks/main.yml` (apt Caddy, systemd, `caddy validate`); Caddy `log`
  directive and `log_credentials` docs via context7 (`/caddyserver/website`).
- Revision 1 (2026-11-29): `review-1.md`, `correction-brief-1.md`, `mission.md` (A2 revised, pilot
  decisions); LiteLLM v1.109.1 source extracted read-only from the pinned local image (§8.2);
  homelab `vpngate/ansible/roles/wireguard/{defaults/main.yml,templates/docker-compose.yml.j2}`,
  `docs/superpowers/specs/2026-04-28-network-migration-192-168-10-design.md`.

## 2. Current state (facts)

### 2.1 Compose stack `/opt/litellm`

| Item | Value |
|---|---|
| Files | `docker-compose.yml`, `config.yaml`, `.envrc` (direnv, reads `pass show litellm/*`), `.env` (0 bytes), `tutoriel-liteLLM.md`, `Untitled.md`; dir `xgueret:root 0755`, not a git repo |
| Compose project | `litellm`, default network `litellm_default` (172.20.0.0/16, gw 172.20.0.1) |
| `litellm-litellm-1` | `ghcr.io/berriai/litellm:v1.109.1@sha256:11175975a3093e05e92faee2fe2fe3412a3ae2fcaa849eb0fe25d5f0d8bcb2e9`, `127.0.0.1:4000:4000`, cmd `--config /app/config.yaml --port 4000`, bind `config.yaml` read-only, `extra_hosts host.docker.internal:host-gateway`, `unless-stopped`, runs as root, no healthcheck |
| `litellm-db-1` | `postgres:16.16-alpine3.24@sha256:81e77a4833487b8132fe4b00bedd39dc3f74b8641e387f19312a48f7de218c2e`, no published port, volume `litellm_pgdata` → `/var/lib/postgresql/data`, healthcheck `pg_isready -U litellm -d litellm` (5 s, 10 retries), `unless-stopped` |
| Env names (litellm) | `ANTHROPIC_API_KEY`, `DEEPSEEK_API_KEY`, `GROQ_API_KEY`, `LITELLM_MASTER_KEY`, `LITELLM_SALT_KEY`, `UI_USERNAME`, `UI_PASSWORD`, `DATABASE_URL` |
| Env names (db) | `POSTGRES_DB=litellm`, `POSTGRES_USER=litellm`, `POSTGRES_PASSWORD` |
| pass entries | `litellm/{anthropic_api_key,deepseek_api_key,groq_api_key,master_key,salt_key,postgres_password,ui_password}`; `UI_USERNAME` is a literal in `.envrc` |
| Volume `litellm_pgdata` | created 2026-11-16, 73 MB, compose labels `project=litellm`, `volume=pgdata` |
| Database | PostgreSQL 16.16, db `litellm` 15 MB, ~100 `LiteLLM_*` tables + `_prisma_migrations` |
| Row counts | `VerificationToken` 8, `UserTable` 1, `SpendLogs` 263, `ProxyModelTable` 0, `CredentialsTable` 0, `TeamTable` 0 |
| Probes | `/health/liveliness` 200; `/health/readiness` 200 `{"status":"healthy","db":"connected"}` (no version field); `/ui/` 200 |

`config.yaml`: 11 models (3 `anthropic/*`, 2 `deepseek/*`, 3 `groq/*`, 3 `ollama_chat/*` with
`api_base: http://host.docker.internal:11434`); keys referenced as `os.environ/<NAME>`;
`litellm_settings: {drop_params: true, num_retries: 2, request_timeout: 600}`;
`general_settings: {master_key: os.environ/LITELLM_MASTER_KEY}`. Models live only in the file
(no DB-stored model or credential).

### 2.2 Host

- LAN `wlo1` 192.168.10.217/24. Ollama listens on `*:11434` (all interfaces).
- `DOCKER-USER` jumps: `OPEN-WEBUI-INGRESS`, `PORTAINER-INGRESS`; no LiteLLM chain.
- Local images: the LiteLLM image is also tagged `main-stable` (same ID); `postgres:16-alpine`
  carries the pinned digest. A cutover at the same versions needs no download.

### 2.3 Homelab

- Pi-hole `pihole_local_records`: every `*.internal` → 192.168.10.70 (Caddy).
- Caddy `caddy_backends`: `openwebui` → `http://192.168.10.217:3030`, `portainer` →
  `https://192.168.10.217:9443` (skip verify), both `tls_internal: true`.
  `restrict_admin_lan` only guards `/api/admin*` (Open WebUI style), not LiteLLM routes.
- Deploy: `cd caddy/ansible && ansible-playbook deploy.yml --tags caddy`, same for pihole.
- Caddy :443 is forwarded from the Internet by the operator box (`caddy/ansible/group_vars/caddy/all/main.yml:64-65`,
  ufw allows 443 at `:15`); `tls_internal` vhosts have no source restriction (`Caddyfile.j2:20-37`).
  A plain `litellm.internal` vhost would be reachable from outside via SNI/Host (review-1 F2).
- LXC plan (untracked, branch `docs/litellm-lxc-plan`, status "PROPOSITION, rien n'est
  implémenté"): LiteLLM native in LXC `litellm-72` (192.168.10.72), Postgres local, served as
  `https://litellm.internal` to Hermes (hermes-31) with per-profile virtual keys and a Claude
  budget; decisions D1–D7 open. Same hostname as this mission, different host.
- Homelab local `main` is 30 commits behind `origin/main`; S3 worktree must start from `origin/main`.

## 3. Target architecture

```
 LAN client / Hermes                       laptop 192.168.10.217
   https://litellm.internal                ┌───────────────────────────────────────────┐
     │                                     │ DOCKER-USER → LITELLM-INGRESS             │
     ▼                                     │   src 192.168.10.70 RETURN, :4000 DROP    │
 Pi-hole .71 → A 192.168.10.70             │                                           │
     ▼                                     │ network "litellm" (user bridge)           │
 Caddy .70  tls internal                   │  ┌──────────────┐    ┌──────────────────┐ │
   reverse_proxy http://192.168.10.217:4000──►│ litellm      │───►│ litellm-db       │ │
                                           │  │ 0.0.0.0:4000 │    │ postgres 16, no  │ │
                                           │  │ /etc/litellm/│    │ published port   │ │
                                           │  │ config.yaml  │    │ vol litellm_pgdata│ │
                                           │  └──────┬───────┘    └──────────────────┘ │
                                           │         └─ host.docker.internal:11434 ──► Ollama
                                           └───────────────────────────────────────────┘
```

Default (role defaults): bind `127.0.0.1:4000`, no filter. LAN exposure only through
`group_vars/all/vars.yml`, filter installed before the container is published.

## 4. Role `litellm`

### 4.1 Layout

```
roles/litellm/
├── defaults/main.yml      overridable settings (below)
├── vars/main.yml          derived: lan_exposed, container port, image refs, local URL
├── meta/main.yml          dependencies: [docker]
├── tasks/main.yml         validate → network/volume → preflight → config → db → filter → app → health → filter absent
├── templates/config.yaml.j2
└── README.md              ops: install, update, backup/restore, rollback, LAN, removal
```

Wiring: `roles/bootstrap/tasks/main.yml` include block (tag `litellm` on the task and under
`apply: tags:`), `Makefile` `play-litellm: TAGS := litellm` + `.PHONY`, README tag row and role
tree line, CLAUDE.md role list (pattern B bullet). No change to `docker_port_filter` templates
(Open WebUI and Portainer rendered files must stay byte-identical).

### 4.2 Variables

`defaults/main.yml`:

| Variable | Default | Note |
|---|---|---|
| `litellm_image` | `ghcr.io/berriai/litellm` | |
| `litellm_version` | `v1.109.1` | asserted `^v\d+\.\d+\.\d+$` |
| `litellm_image_digest` | `sha256:11175975…bcb2e9` (full value §2.1) | asserted `^sha256:[0-9a-f]{64}$` (decision B3) |
| `litellm_db_image` | `postgres` | |
| `litellm_db_version` | `16.16-alpine3.24` | major must match the data dir (16) |
| `litellm_db_image_digest` | `sha256:81e77a48…218c2e` (full value §2.1) | |
| `litellm_container_name` / `litellm_db_container_name` | `litellm` / `litellm-db` | |
| `litellm_network_name` | `litellm` | user-defined bridge, DNS by container name |
| `litellm_db_volume_name` | `litellm-db` | this laptop overrides to `litellm_pgdata` (decision C1) |
| `litellm_db_name` / `litellm_db_user` | `litellm` / `litellm` | must match the existing cluster |
| `litellm_config_dir` | `/etc/litellm` | `config.yaml` root:root 0644 (holds no secret) |
| `litellm_model_list` | `[]` | rendered into `config.yaml` (decision B2) |
| `litellm_settings` | `{}` | rendered as `litellm_settings` |
| `litellm_bind_address` / `litellm_host_port` | `127.0.0.1` / `4000` | |
| `litellm_allowed_sources` | `[]` | required when exposed |
| `litellm_proxy_base_url` | `""` | sets `PROXY_BASE_URL` only if non-empty; S2 verifies whether the UI needs it behind Caddy |
| `litellm_master_key`, `litellm_salt_key`, `litellm_db_password`, `litellm_ui_password` | `""` | vault aliases; asserted non-empty (master key `^sk-`), never echoed |
| `litellm_ui_username` | `admin` | |
| `litellm_provider_env` | `{}` | map env name → value, e.g. `ANTHROPIC_API_KEY`; values from vault |
| `litellm_health_timeout` | `180` | |
| `litellm_disable_api_docs` | `true` | sets `NO_DOCS`, `NO_REDOC`, `NO_OPENAPI` (§8.2, decision D1) |

`vars/main.yml`: `litellm_lan_exposed` (bind not `^127\.`), `litellm_container_port: 4000`,
`litellm_image_ref: "{{ litellm_image }}:{{ litellm_version }}@{{ litellm_image_digest }}"`,
`litellm_db_image_ref` likewise, `litellm_local_url: http://127.0.0.1:{{ litellm_host_port }}`
(or the bind address when it is neither `0.0.0.0` nor loopback).

This laptop (`group_vars/all/vars.yml`, after the loopback cutover is verified):

```yaml
litellm_master_key: "{{ vault_litellm_master_key | default('') }}"
litellm_salt_key: "{{ vault_litellm_salt_key | default('') }}"
litellm_db_password: "{{ vault_litellm_db_password | default('') }}"
litellm_ui_password: "{{ vault_litellm_ui_password | default('') }}"
litellm_ui_username: "{{ vault_litellm_ui_username | default('admin') }}"
litellm_provider_env:
  ANTHROPIC_API_KEY: "{{ vault_litellm_anthropic_api_key | default('') }}"
  DEEPSEEK_API_KEY: "{{ vault_litellm_deepseek_api_key | default('') }}"
  GROQ_API_KEY: "{{ vault_litellm_groq_api_key | default('') }}"
litellm_db_volume_name: litellm_pgdata
litellm_model_list: [...]          # the 11 entries of /opt/litellm/config.yaml, no secret inside
litellm_settings: {drop_params: true, num_retries: 2, request_timeout: 600}
# second play, exposure:
litellm_bind_address: "0.0.0.0"
litellm_allowed_sources: ["192.168.10.70"]
```

`| default('')` keeps CI and the smoke VM working; the role's asserts then fail closed on an
empty secret. Smoke `Vagrantfile` gets dummy `vault_litellm_*` stubs (`sk-smoke-…`), as the
smoke guide requires for new vault variables.

### 4.3 Containers and network

- Network `litellm` (`community.docker.docker_network`). Not `internal: true`: the app needs
  egress to Anthropic/DeepSeek/Groq.
- `litellm-db`: pinned ref, `container_default_behavior: no_defaults`, `restart_policy:
  unless-stopped`, network `litellm` (alias `litellm-db`), volume → `/var/lib/postgresql/data`,
  env `POSTGRES_DB/USER/PASSWORD` (`no_log: true`), healthcheck `pg_isready -U litellm -d litellm`,
  `state: healthy` + `healthy_wait_timeout`, **no published port**.
  `POSTGRES_PASSWORD` only initialises an empty data dir; on an adopted volume the vault value
  must equal the existing role password or the app cannot connect (checked by readiness `db`).
- `litellm`: pinned ref, `pull: missing`, `restart_policy: unless-stopped`, `no_defaults`,
  network `litellm`, `etc_hosts: {host.docker.internal: host-gateway}` (Ollama reachability, same
  as today and as `open_webui`), mount `{{ litellm_config_dir }}/config.yaml:/app/config.yaml:ro`,
  `command: [--config, /app/config.yaml, --port, "4000"]`, published
  `{{ bind }}:{{ host_port }}:4000`, env = `LITELLM_MASTER_KEY`, `LITELLM_SALT_KEY`,
  `UI_USERNAME`, `UI_PASSWORD`, `DATABASE_URL`
  (`postgresql://litellm:{{ litellm_db_password | urlencode }}@litellm-db:5432/litellm`),
  optional `PROXY_BASE_URL`, `NO_DOCS`/`NO_REDOC`/`NO_OPENAPI` when `litellm_disable_api_docs`,
  plus `litellm_provider_env`. `no_log: true` on the task.
  `restart: true` when the config template changed (Docker does not see bind-mount content).
- Ollama: unchanged mechanism. `ollama_chat/*` entries keep
  `api_base: http://host.docker.internal:11434`; Ollama already listens on all interfaces, so
  traffic from the bridge gateway reaches it.
- Secrets in container env are visible to `docker inspect` (members of `docker` = root). Same
  exposure as today; LiteLLM has no `_FILE` variant for these. Accepted, documented in the README.

### 4.4 Task flow (`tasks/main.yml`)

1. Assert inputs (quiet, messages never contain values): versions, digests, IPv4 bind, port,
   sources list, sources non-empty when exposed, master key `^sk-`, salt/db/UI passwords non-empty.
2. apt `python3-requests`.
3. `docker_network` `litellm`; `docker_volume` (`recreate: never`, no label management, so the
   compose labels on `litellm_pgdata` are left as they are).
4. Preflight, `changed_when: false`, `check_mode: false`: `docker ps -q --filter
   volume=<vol>` must return no container other than `litellm-db`. Fails with "stop the compose
   stack first" otherwise. Prevents two Postgres servers on one data directory.
   Then the data-dir major check: `PG_VERSION` read from the volume (disposable container,
   `--network none`) must equal the image major when present (§11).
5. `file` `/etc/litellm` 0755, `template` `config.yaml.j2` → `config.yaml` 0644 (register).
6. `litellm-db` container (healthy).
7. `import_role docker_port_filter tasks_from: present` when exposed, with
   `name: litellm`, `chain: LITELLM-INGRESS`, `label: LiteLLM`, `owner_role: litellm`,
   host/container port 4000, `container_info_no_log: true`.
8. `litellm` container.
9. `uri {{ litellm_local_url }}/health/readiness` until 200 and `json.db == "connected"`
   (`retries = ceil(timeout/5)`, `delay: 5`, `changed_when: false`, skipped in check mode).
10. Version check: `docker_container_info` (`no_log`), assert `Config.Image == litellm_image_ref`
    and the container's image ID equals the ID of the pinned local image (`docker_image_info`).
    Readiness has no version field in v1.109.1; S2 may add an unauthenticated version probe if
    one exists, not required.
11. `import_role docker_port_filter tasks_from: absent` when not exposed.

Admin gate (guide item 7): LiteLLM has no first-visitor setup page; the UI accepts
`UI_USERNAME`/`UI_PASSWORD` (or the master key when `UI_PASSWORD` is unset). Step 1 asserts both
secrets are set, so the UI is never published without credentials.

### 4.5 config.yaml template

```yaml
# Ansible managed (role litellm)
model_list: {{ litellm_model_list | to_nice_yaml(indent=2) }}
litellm_settings: {{ litellm_settings | to_nice_yaml(indent=2) }}
general_settings:
  master_key: os.environ/LITELLM_MASTER_KEY
```

(exact Jinja layout settled in S2; content equivalent to today's file). Provider keys stay
`os.environ/<NAME>` references; the file never contains a secret.

### 4.6 Idempotence

- `pull: missing` + pinned ref → no pull, no recreate until a variable changes.
- Env, mounts, ports, network are deterministic → second run `changed=0` (AC1).
- Template restart only when the rendered file changes.
- Preflight and probes `changed_when: false`.
- Known benign item: none expected; `deb822` stray field does not apply (no apt repo).

## 5. Secret flow (pass/direnv → ansible-vault)

Vault keys (encrypted `group_vars/all/vault/main.yml`): `vault_litellm_master_key`,
`vault_litellm_salt_key`, `vault_litellm_db_password`, `vault_litellm_ui_username`,
`vault_litellm_ui_password`, `vault_litellm_anthropic_api_key`, `vault_litellm_deepseek_api_key`,
`vault_litellm_groq_api_key`. Mapping to pass: `master_key`, `salt_key`, `postgres_password`,
`ui_password`, `anthropic_api_key`, `deepseek_api_key`, `groq_api_key` under `litellm/`; the UI
username is the literal in `/opt/litellm/.envrc` (the owner reads it himself).

Owner procedure (review-1 F4). Where and what is visible:

- Run it in a **private terminal** that is not a Herdr pane and not shared with any agent session
  (no Claude Code, no Codex in that window, no screen sharing). Agents never run it and never
  read its output.
- The values **are visible in plaintext in the owner's own editor buffer** while the vault is
  open (`make vault-edit` decrypts into a temporary file). They do not go to the shell history or
  to stdout. Close the editor promptly; pre-commit's vault check blocks a plaintext commit.

YAML-safe insertion: write each value as a **double-quoted YAML scalar produced by a converter**,
never typed by hand, so quotes, `#`, `:` or backslashes in a value cannot break the file. Inside
the vault editor (vim):

```vim
" one line per key; each command inserts:  <name>: "<escaped value>"
:r !printf 'vault_litellm_master_key: \%s\n' "$(pass show litellm/master_key | head -n1 | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read().rstrip("\n")))')"
" repeat with: salt_key → vault_litellm_salt_key, postgres_password → vault_litellm_db_password,
"              ui_password → vault_litellm_ui_password, anthropic_api_key → vault_litellm_anthropic_api_key,
"              deepseek_api_key → vault_litellm_deepseek_api_key, groq_api_key → vault_litellm_groq_api_key
" then type:   vault_litellm_ui_username: "<literal from .envrc>"
:wq
```

`json.dumps` output is a valid YAML double-quoted scalar (JSON ⊂ YAML 1.2) and escapes `"` and
`\`. `head -n1` keeps the first line of the pass entry only, the pass convention for the secret.
Check after saving, still in the private terminal, without printing values:

```bash
ansible-vault view group_vars/all/vault/main.yml \
  | python3 -c 'import sys,yaml; d=yaml.safe_load(sys.stdin); print(sorted(k for k in d if k.startswith("vault_litellm_")))'
```

(prints the 8 key names only).

- `LITELLM_SALT_KEY` must be byte-identical to `pass litellm/salt_key` (LiteLLM docs: never
  change it after a model/credential is stored). Today `CredentialsTable` and `ProxyModelTable`
  are empty, so a mismatch would break little now, but continuity is kept regardless.
  Readiness only proves the DB password; salt and master-key equality are confirmed by the owner
  without displaying values:
  `cmp <(pass show litellm/salt_key | head -n1) <(ansible-vault view group_vars/all/vault/main.yml | python3 -c 'import sys,yaml; print(yaml.safe_load(sys.stdin)["vault_litellm_salt_key"])') && echo SAME`
  (same for `master_key`; private terminal; prints only `SAME` or a `cmp` difference offset).
- Master key kept identical (clients and `Untitled.md` scripts use it). Virtual keys are stored
  hashed and do not depend on the master or salt key.
- `pass` stays the owner's source; the vault is a copy. Rotation = change pass, re-run the
  insertion for that key, `make play-litellm`. The salt key is never rotated.

## 6. Data migration and backups

Decided (C1): **adopt** `litellm_pgdata` as is, at identical images (Postgres 16.16 same digest,
LiteLLM v1.109.1 same digest, C3): no data-dir upgrade, no Prisma migration. Rollback to compose
reuses the same volume (labels intact).

Backups are **hard gates** of the cutover (review-1 F1). Principles:

- One script run, `set -Eeuo pipefail`, an `ERR` trap kept armed through **every** success gate,
  including `SHA256SUMS` and its own `sha256sum -c` (review-2 F1); it is disarmed only on the line
  before `BACKUP_OK`.
- Every artefact written as `*.partial` in a `0700` directory under `umask 077`, renamed only after
  its own validation.
- Helper image = the **pinned Postgres image already present locally**
  (`postgres@sha256:81e77a4833487b8132fe4b00bedd39dc3f74b8641e387f19312a48f7de218c2e`),
  run with `--pull never --network none`: no download, no network.
- Application writes quiesced first: the LiteLLM container is stopped before the reference counts
  and the dump, so counts, dump and cold copy describe the same recovery point.
- The dump is proven by a **disposable restore** into a throwaway container (no volume, no
  network, trust auth, no password involved) and a count comparison; the cold archive by
  `gzip -t` and a full `tar -t` listing.
- Any failure → no container removed, original stack restarted **and verified**, cutover aborted.
  The abort handler checks every restart step: DB `docker start` exit code, DB readiness bounded to
  60 s, app started only if the DB is ready, app readiness bounded to 90 s and required to report
  `"db":"connected"`, both containers `Running`. It prints "original stack VERIFIED running" only
  when all of that holds; otherwise it prints `automatic recovery FAILED`, which part failed, and the
  exact owner action (compose file is still in place at this stage, so `docker compose up -d` via
  direnv is the manual recovery).

The script lives in the role as `roles/litellm/files/litellm-cutover-backup.sh` or in `bin/`
(S2 choice, like `bin/open-webui-volume.sh`); its logic:

```bash
#!/usr/bin/env bash
set -Eeuo pipefail
PG='postgres@sha256:81e77a4833487b8132fe4b00bedd39dc3f74b8641e387f19312a48f7de218c2e'
APP=litellm-litellm-1 DB=litellm-db-1 VOL=litellm_pgdata CHECK=litellm-restore-check
READY_URL=http://127.0.0.1:4000/health/readiness
B=~/backups/litellm/$(date +%Y%m%d-%H%M%S); umask 077; mkdir -p "$B"; chmod 700 "$B"

db_ready() {   # bounded: 60 x 1 s
  for _ in $(seq 60); do docker exec "$1" pg_isready -U litellm -d litellm -q && return 0; sleep 1; done
  return 1
}
app_ready() {  # bounded: 90 x 1 s; readiness must report the DB connected
  for _ in $(seq 90); do
    curl -fsS -m 2 "$READY_URL" 2>/dev/null | grep -q '"db":"connected"' && return 0; sleep 1
  done
  return 1
}
running() { [ "$(docker container inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ]; }

abort() {      # every step is checked; success is only claimed after verification
  trap - ERR; set +e
  docker rm -f "$CHECK" >/dev/null 2>&1
  local db_ok=no app_ok=no
  docker start "$DB" >/dev/null && db_ready "$DB" && db_ok=yes
  [ "$db_ok" = yes ] && docker start "$APP" >/dev/null && app_ready && running "$DB" && running "$APP" && app_ok=yes
  if [ "$app_ok" = yes ]; then
    echo "ABORT: backup failed; original stack VERIFIED running (db ready, readiness db connected); nothing removed; files kept in $B" >&2
  else
    echo "ABORT: backup failed AND automatic recovery FAILED (db_ready=$db_ok, app_ready=$app_ok); nothing removed; files kept in $B" >&2
    echo "OWNER ACTION: cd /opt/litellm && direnv exec . docker compose up -d && docker compose ps && curl -s $READY_URL" >&2
    echo "  expected {\"status\":\"healthy\",\"db\":\"connected\"}; if the DB does not start: docker logs --tail 50 $DB; do not delete $VOL" >&2
  fi
  exit 1
}
trap abort ERR

running "$DB"; running "$APP"                                       # 0. preconditions
COUNTS="select 'tokens',count(*) from \"LiteLLM_VerificationToken\" union all
select 'users',count(*) from \"LiteLLM_UserTable\" union all select 'spend',count(*) from \"LiteLLM_SpendLogs\"
union all select 'teams',count(*) from \"LiteLLM_TeamTable\" union all select 'models',count(*) from \"LiteLLM_ProxyModelTable\"
union all select 'creds',count(*) from \"LiteLLM_CredentialsTable\" union all select 'migrations',count(*) from _prisma_migrations order by 1;"

docker stop -t 30 "$APP"                                            # 1. quiesce writes
docker exec "$DB" psql -U litellm -d litellm -XAtq -c "$COUNTS" > "$B/counts-before.txt"
[ -s "$B/counts-before.txt" ]
docker exec "$DB" pg_dump -U litellm -d litellm -Fc > "$B/litellm.dump.partial"   # 2. dump
[ -s "$B/litellm.dump.partial" ]

docker run -d --name "$CHECK" --pull never --network none \
  -e POSTGRES_HOST_AUTH_METHOD=trust -e POSTGRES_USER=litellm -e POSTGRES_DB=litellm "$PG" >/dev/null
db_ready "$CHECK"                                                   # 3. disposable restore
docker exec -i "$CHECK" pg_restore -U litellm -d litellm --exit-on-error --no-owner < "$B/litellm.dump.partial"
docker exec "$CHECK" psql -U litellm -d litellm -XAtq -c "$COUNTS" > "$B/counts-restored.txt"
cmp "$B/counts-before.txt" "$B/counts-restored.txt"
docker rm -f "$CHECK" >/dev/null
mv "$B/litellm.dump.partial" "$B/litellm.dump"

docker stop -t 60 "$DB"                                             # 4. cold archive
if running "$DB"; then false; fi                                # DB really stopped
docker run --rm --pull never --network none --entrypoint sh \
  -v "$VOL":/data:ro -v "$B":/backup "$PG" -c \
  'set -e; umask 077; tar czf /backup/pgdata.tar.gz.partial -C /data .
   gzip -t /backup/pgdata.tar.gz.partial; tar tzf /backup/pgdata.tar.gz.partial > /dev/null
   mv /backup/pgdata.tar.gz.partial /backup/pgdata.tar.gz'
cp -a /opt/litellm "$B/opt-litellm"                                 # 5. files (.envrc: pass paths only)
sha256sum "$B/litellm.dump" "$B/pgdata.tar.gz" > "$B/SHA256SUMS.partial"        # 6. checksums
sha256sum -c --quiet "$B/SHA256SUMS.partial"
mv "$B/SHA256SUMS.partial" "$B/SHA256SUMS"
trap - ERR                                                          # every gate passed
echo "BACKUP_OK $B"     # stack is left STOPPED on purpose: next step is the cutover
```

Notes:

- `docker exec` in the DB container uses the local socket (trust inside the container): no
  password is passed or printed. The restore check uses trust auth on an isolated container.
- `pipefail` + `set -e` make a failed `pg_dump` fatal even though its output is redirected; the
  `-s` tests catch an empty count file or dump.
- No subshell carries a gate: with `set -E` a failing subshell would run the trap twice (seen in
  the stub rehearsal of the rollback script, fixed the same way there).
- Readiness loops are bounded (`db_ready` 60 s, `app_ready` 90 s) and their result is checked:
  `db_ready "$CHECK"` is a plain command, so a timeout triggers the trap.
- Stub rehearsal (S1, no Docker: `docker`, `curl`, `cp`, `sha256sum` replaced by test doubles in
  `PATH`, state in a temp dir): success → `BACKUP_OK`, both containers stopped, all artefacts
  present; failure injected at dump, restore, restore-check readiness, DB stop, archive, file
  copy and `SHA256SUMS` → `ABORT … VERIFIED running`, both containers running; failure plus a
  failed DB start, a DB never ready, a failed app start, or app readiness never reached →
  `automatic recovery FAILED (db_ready=…, app_ready=…)` + owner action, and the app is not started
  when the DB is not ready. Re-run on Docker in S2 (§11).
- The backup directory holds hashed keys, spend logs and the DB role password hash: treat it as
  a secret (0700, not synced, not committed).
- `cmp` of counts proves completeness at row-count level for the tables that matter, plus the
  migration history; it is not a byte-level comparison.

Restore paths (used by rollback if the volume itself is damaged):

- Cold archive into a new volume:
  `docker volume create litellm_pgdata_restore && docker run --rm --pull never --network none --entrypoint sh -v litellm_pgdata_restore:/data -v "$B":/backup:ro "$PG" -c 'tar xzf /backup/pgdata.tar.gz -C /data'`,
  then point `litellm_db_volume_name` (managed) or the compose volume at it.
- Logical dump (review-2 reservation: no writer during restore). Owner-run (the DB password is
  needed): on a new volume `litellm_pgdata_restore`, start **only** a temporary DB from the pinned
  image (`docker run -d --name litellm-db-restore --pull never --network none -v litellm_pgdata_restore:/var/lib/postgresql/data`
  with `POSTGRES_USER=litellm`, `POSTGRES_DB=litellm` and `POSTGRES_PASSWORD` passed from
  `pass` through an env file in the private terminal, never on the command line), wait for
  `pg_isready`, then
  `docker exec -i litellm-db-restore pg_restore -U litellm -d litellm --exit-on-error --no-owner < "$B/litellm.dump"`
  into the empty database, run the §6 counts query and `cmp` with `counts-before.txt`. Only when
  they match: `docker stop -t 60 litellm-db-restore && docker rm litellm-db-restore`, then point
  `litellm_db_volume_name` (managed) or the compose volume at `litellm_pgdata_restore` and start
  the stack; the role's adoption preflight (§4.4) then sees an initialised, unused volume. No
  LiteLLM process runs against the target before the counts match.

## 7. Cutover plan

Executed by the executor only after the owner's go announced in its tab, except the steps marked
**owner** (they need secrets). Each step has a stop condition. Failure contract (review-2 F5):

- Failure inside step 2 → the §6 `ERR` trap restarts and verifies the original stack, or prints
  the owner action.
- Failure at any point from step 3 on (including a partial step 3, a role failure in step 4
  before, between or after container creation, and steps 5–7) → stop, then run **one** recovery
  script, `litellm-rollback.sh` (below), which reads the actual state instead of assuming which
  step was reached. Report.
- The owner keeps the maintenance window exclusive from step 2 to handover: the volume preflight
  and the compose rename reduce accidental concurrency, they are not a lock.

0. **Preconditions**: role on the branch; lint, syntax-check, smoke replays green (§11); vault
   filled and salt/master equality confirmed by the owner (§5); `group_vars` with loopback
   settings only; route inventory (§8.2) reviewed.
1. **Baseline, owner** (secrets, before quiesce): `GET /v1/models` with the master key (count
   only); one chat call per provider family (Anthropic, DeepSeek, Groq, Ollama) with an existing
   virtual key; UI login at `http://localhost:4000/ui`; the key list shows 8 keys.
2. **Backup gate** (§6 script). Stop condition: anything but `BACKUP_OK`. On success both old
   containers are stopped, the data point is frozen.
3. **Neutralise compose before the managed DB starts** (C2, moved here by the pilot):
   `mv /opt/litellm/docker-compose.yml /opt/litellm/docker-compose.yml.disabled`, then
   `docker rm litellm-litellm-1 litellm-db-1 && docker network rm litellm_default`, then
   `[ -z "$(docker ps -aq --filter volume=litellm_pgdata)" ]` (no container left on the volume).
   No `docker compose down` (needs the direnv env; `-v` would delete the volume).
   Partial states (rename done but one `rm` or the network removal failed) are not repaired by
   hand: stop and run `litellm-rollback.sh`, which handles them (rehearsed, §11 R2).
4. `make play-litellm` (loopback), then again: second run `changed=0`.
5. **After-checks**, in this order: (a) counts query from §6 run against `litellm-db` before any
   traffic → `cmp` with `counts-before.txt`; (b) readiness `db: connected`; (c) **owner**: same
   checks as step 1 (8 keys, a virtual key authenticates, one call per provider incl. Ollama from
   the managed container, UI login) (AC2).
6. **Route negative tests on loopback** (§8.2) → all expected codes.
7. **Exposure**: add `litellm_bind_address`/`litellm_allowed_sources`, `make play-litellm` twice;
   `sudo iptables -S DOCKER-USER`, `sudo iptables -v -n -L LITELLM-INGRESS`,
   `systemctl is-enabled litellm-firewall.service`; from `dns-71`: `curl -m 5 http://192.168.10.217:4000/` → timeout.
8. S3 homelab (§9), then AC3 checks including the external negative test.

Recovery after step 3, state-driven (AC5, review-2 F5). Lives next to the backup script
(`roles/litellm/files/` or `bin/`, S2 choice). Owner-run: step 4 needs `pass` through direnv.
Re-runnable: it converges from whatever state it finds, and stops with `ROLLBACK_FAILED` + an owner
action on anything it must not guess.

| Observed state | Action |
|---|---|
| Docker daemon unreachable, `docker ps` error, an `ansible-playbook` run still active | hard stop (a Docker error is never read as "container absent") |
| Managed `litellm` / `litellm-db` present (running or not) | app first: `docker stop -t 30`, `docker rm`; then DB: `docker stop -t 60`, `docker rm`; any real error → hard stop; absence re-checked |
| Managed containers genuinely absent (role failed at an assert/preflight, or before the app) | skipped, no error |
| A running container other than `litellm-db-1` mounts `litellm_pgdata` | hard stop, names it (unknown writer) |
| `docker-compose.yml` present, `.disabled` absent | kept (failure before or during the rename) |
| `.disabled` present, `.yml` absent | renamed back |
| Both present | identical → keep `.yml`; different → hard stop (owner decides) |
| Neither present | hard stop: restore `opt-litellm/docker-compose.yml` from the §6 backup |
| Old containers present (stopped) or removed, `litellm_default` present or removed | `docker compose up -d` starts or recreates them on the labelled volume |
| After start | bounded checks: `pg_isready` (60 s), readiness `"db":"connected"` (90 s), both old containers `Running`, the only running container on the volume is `litellm-db-1`; `ROLLBACK_OK` printed only after all pass |

Exposure (step 7) needs no rollback action: the managed app is gone, so nothing publishes
`0.0.0.0:4000`; the compose app binds `127.0.0.1:4000`; the `LITELLM-INGRESS` filter is harmless
and is removed by a later loopback role run or left until the owner decides.

```bash
#!/usr/bin/env bash
# Owner-run (step 6 needs pass via direnv). Safe to run at any point after BACKUP_OK.
set -Eeuo pipefail
VOL=litellm_pgdata D=/opt/litellm
OLD_APP=litellm-litellm-1 OLD_DB=litellm-db-1
READY_URL=http://127.0.0.1:4000/health/readiness
fail() { echo "ROLLBACK_FAILED: $*" >&2
  echo "OWNER ACTION: inspect with docker ps -a --filter volume=$VOL and ls -l $D; fix the named cause, then re-run this script (it is state-driven and re-runnable). Data damaged: restore paths in design §6." >&2
  exit 1; }
trap 'fail "command failed at line $LINENO: $BASH_COMMAND"' ERR

present() {    # 0 = exists, 1 = genuinely absent; a docker error is fatal, never read as "absent"
  local out
  out=$(docker ps -a --filter "name=^/$1\$" --format '{{.Names}}') || fail "docker ps failed for $1"
  [ "$out" = "$1" ]
}
running() { [ "$(docker container inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ]; }

docker info >/dev/null                                              # 0. daemon reachable
pgrep -f 'ansible-playbook.*playbook.yml' >/dev/null && fail "an ansible-playbook run is still active"

# 1. managed containers, app first: stop + remove those that exist; real errors are fatal (ERR trap)
if present litellm;    then docker stop -t 30 litellm >/dev/null;    docker rm litellm >/dev/null;    fi
if present litellm-db; then docker stop -t 60 litellm-db >/dev/null; docker rm litellm-db >/dev/null; fi
present litellm && fail "managed app still present"
present litellm-db && fail "managed db still present"

# 2. no running container other than the original DB may use the volume
users=$(docker ps --filter volume=$VOL --format '{{.Names}}') || fail "docker ps failed for $VOL"
others=$(printf '%s\n' "$users" | grep -vx "$OLD_DB" || true)
[ -z "$others" ] || fail "running container(s) on $VOL: $others"

# 3. compose file: keep, restore, or stop on ambiguity
if [ -f "$D"/docker-compose.yml ] && [ -f "$D"/docker-compose.yml.disabled ]; then
  cmp -s "$D"/docker-compose.yml "$D"/docker-compose.yml.disabled \
    || fail "both docker-compose.yml and .disabled exist and differ: owner decides"
elif [ -f "$D"/docker-compose.yml.disabled ]; then
  mv "$D"/docker-compose.yml.disabled "$D"/docker-compose.yml
elif [ ! -f "$D"/docker-compose.yml ]; then
  fail "no compose file: restore it from <backup>/opt-litellm/docker-compose.yml"
fi

# 4. recreate (or start) the original stack; compose reuses the labelled volume and network
cd "$D"; direnv exec . docker compose up -d

# 5. verify, bounded; success is printed only after every check
for _ in $(seq 60); do docker exec $OLD_DB pg_isready -U litellm -d litellm -q && break; sleep 1; done
docker exec $OLD_DB pg_isready -U litellm -d litellm -q
ok=no
for _ in $(seq 90); do curl -fsS -m 2 $READY_URL 2>/dev/null | grep -q '"db":"connected"' && { ok=yes; break; }; sleep 1; done
[ "$ok" = yes ] || fail "readiness did not report db connected within 90 s"
running $OLD_APP; running $OLD_DB
[ "$(docker ps --filter volume=$VOL --format '{{.Names}}')" = "$OLD_DB" ] || fail "unexpected container set on $VOL"
trap - ERR
echo "ROLLBACK_OK: original compose stack running, readiness db connected"
```

Stub rehearsal (S1, no Docker; same test doubles as §6): `ROLLBACK_OK` with both old containers
running and `docker-compose.yml` restored from each start state: after the rename (old containers
stopped), step-3 partial (app removed, DB container left), after old-container removal, role
failure before any managed container, after managed DB creation (no app), both managed containers
running; second run on an already recovered state → `ROLLBACK_OK`. Hard stops observed with the
expected message: injected `docker stop litellm` failure, `docker rm litellm-db` failure,
`docker ps` failure, unknown running container on the volume, differing compose files, missing
compose file, failed `compose up`, readiness never reached. The network is not modelled by the
stub; compose recreates `litellm_default` if absent (S2 rehearsal R2 proves it on Docker).

If the data is damaged: restore paths in §6, then the same compose start on the restored volume.
Compose files, `/opt/litellm` and the backups stay until the owner decides (AC5).

## 8. LAN exposure

### 8.1 Layers

```
 Internet ──► box 192.168.10.1 :443 forward ──► Caddy .70 ──► laptop .217:4000 ──► LiteLLM auth
               (caddy group_vars:64-65)           │               │                    │
                                     layer 1: litellm.internal    layer 2:           layer 3: master /
                                     vhost answers 403 unless     DOCKER-USER         virtual key, UI
                                     source ∈ LAN/VPN (§9)        src .70 only        password (§8.2)
```

- Port 4000 serves the OpenAI-compatible API, management routes and `/ui`. Path filtering is
  impractical (the UI calls the management API), so the whole vhost is source-restricted (A2 revised).
- Laptop: `0.0.0.0:4000` + `LITELLM-INGRESS` (src 192.168.10.70 RETURN, `:4000` DROP), boot unit
  `litellm-firewall.service` (fail-closed). The filter sees Caddy's address for every proxied
  request, so it cannot tell LAN from Internet clients: that distinction is Caddy's job (§9).
- Postgres is never published.
- Out of scope, noted: Ollama listens on `*:11434`, unfiltered on the LAN → BACKLOG entry.

### 8.2 Unauthenticated route inventory, pinned image v1.109.1 (review-1 F3)

Method: code reading of the exact local image
(`ghcr.io/berriai/litellm:v1.109.1@sha256:11175975…bcb2e9`), extracted with
`docker run --rm --network none --pull never --entrypoint sh <image> -c 'cd …/litellm/proxy; tar cf - .'`,
no env, no mount, no network, running containers untouched. Package
`/app/.venv/lib/python3.13/site-packages/litellm`, `importlib.metadata.version` = 1.109.1.
Not a runtime proof: §8.3 tests are mandatory before exposure.

How auth is decided:

- Per route, `Depends(user_api_key_auth)` (`litellm/proxy/auth/user_api_key_auth.py:4304`), not a
  global middleware. Exact-match bypass for `LiteLLMRoutes.public_routes`
  (`user_api_key_auth.py:2277-2281`, list in `litellm/proxy/_types.py:735-755`, checked by the
  executor in the extracted source).
- `public_routes` = `/routes`, `/`, `/health/liveliness`, `/health/liveness`, `/test`,
  `/config/yaml`, `/.well-known/litellm-ui-config` (+ `/litellm/` prefix), `/public/model_hub`
  family, `/public/agent_hub`, `/public/mcp_hub`, `/public/skill_hub`,
  `/public/litellm_model_cost_map`, `/moyai/connect/exchange`.
- `master_key is None` → no-auth mode (`user_api_key_auth.py:2555`): the role's
  non-empty `^sk-` assert on the master key is therefore a security control, not hygiene.
- `general_settings.public_routes` is enterprise-only (`auth/auth_utils.py:994-998`): no effect on OSS.
- `/ui`, `/_next`, `/swagger` are static mounts (`proxy_server.py:2790-2802`, `:2939`).
- `/metrics` requires auth by default (`_route_requires_auth_despite_public`, `:209-214`).

Intentionally public responses (no key):

| Route | Exposes | Risk |
|---|---|---|
| `/health/liveliness`, `/health/liveness`, `/health/readiness` | liveness; `{"status","db"}` | low |
| `/`, `/docs`, `/redoc`, `/openapi.json`, `/routes` | API schema, route list | low-med (recon) → disabled by role env `NO_DOCS`, `NO_REDOC`, `NO_OPENAPI` (`utils.py:9399-9456`, no licence check); `/routes` stays |
| `/test`, `/config/yaml` | static stub (`{"route":…}`, `{"hello":"world"}`), no real config; `/config/yaml` is `GET` with a required `ConfigYAML` JSON body whose fields are all optional (`proxy_server.py:21190-21213`, `_types.py:3154`) | low |
| `/.well-known/litellm-ui-config`, `/get/ui_settings`, `/get/ui_theme_settings`, `/get_image`, `/get_logo_url`, `/get_favicon` | UI flags, proxy base URL, logo | low |
| `/public/*` hubs | only groups explicitly made public: none in our config | low |
| `/public/litellm_model_cost_map` | price map, may include runtime deployment names unless `?catalog_only=true` | medium: reveals model names, no keys |
| `/login`, `/v2/login`, `/v3/login*`, `/fallback/login` | session JWT on valid UI credentials | medium-high: brute-force surface; `LoginThrottle` exists (`auth/login_throttle.py`) |
| `/sso/*`, `/onboarding/*`, MCP OAuth discovery (`/.well-known/oauth-*`, `/register`, `/authorize`, `/token`), `/moyai/connect/exchange`, `GET /v1/traces*` | OAuth / invite flows; behaviour not fully read | verify live (§8.3) |

No route found that returns keys, spend, env or real config, or triggers a provider call,
without a key. Inference, `/v1/models`, `/model/*`, `/key/*`, `/user/*`, `/spend/*`,
`/global/spend`, pass-through prefixes (`/anthropic/*`, `/gemini/*`, …) all require a key;
MCP routes authenticate inside the handler (verify live).

### 8.3 Negative tests (S2 step 6 on loopback, repeated in S3 through Caddy from a LAN client)

No key sent, expected `401` (or `403`) with an auth error body:

- Inference: `POST /v1/chat/completions`, `POST /chat/completions`, `POST /v1/embeddings`,
  `GET /v1/models`, `GET /models`, `POST /v1/messages`, `POST /anthropic/v1/messages`,
  `POST /gemini/v1beta/models/x:generateContent`, `POST /vertex_ai/discovery/x`, `POST /realtime/calls`, `POST /mcp`.
- Management: `GET /key/list`, `POST /key/generate`, `GET /user/list`, `GET /team/list`,
  `GET /spend/logs`, `GET /global/spend`, `GET /model/info`, `GET /health`,
  `GET /health/readiness/details`, `GET /metrics`.
- Wrong key (`Authorization: Bearer sk-bogus`, `x-api-key: sk-bogus`, `x-goog-api-key: bogus`) on
  `/v1/chat/completions` and `/key/list` → 401.
- Public baseline, body inspected: `/health/liveliness`, `/health/readiness` 200; `/`, `/docs`,
  `/redoc`, `/openapi.json` → 404 with the role's `NO_*` env; `/test` stub body only;
  `/config/yaml` twice (review-2 reservation): `GET` with `-H 'Content-Type: application/json' -d '{}'`
  (valid dummy input) → 200 `{"hello":"world"}`; bare `GET` without body → 422 FastAPI request
  validation error (`"detail"` about the missing body), classified as input validation on a public
  stub, **not** an auth decision and not exposure; anything else (real config, env, keys) blocks;
  `/public/litellm_model_cost_map` with and without `?catalog_only=true` (record whether model
  names leak); MCP OAuth `/register` and `/moyai/connect/exchange` create nothing.
- Login: wrong password → 401; repeated attempts reach the throttle (429). Record the threshold.

Any unexpected 2xx on a non-public route blocks exposure (step 7) until analysed.

Hardening kept for later (owner): per-user DB admin + `general_settings.disable_env_credential_login: true`
(`login_utils.py:158,179`, no licence check). Create the DB admin first or the UI locks out.
`DISABLE_ADMIN_UI` only affects SSO paths in this version (not a UI kill switch).

## 9. Homelab DNS + Caddy (S3, own worktree from `origin/main`)

### 9.1 Source ranges (read from homelab, not guessed)

| Range | Source in `~/Workspace/02-infrastructure/homelab` | Role |
|---|---|---|
| `192.168.10.0/24` | `docs/superpowers/specs/2026-04-28-network-migration-192-168-10-design.md:19` ("Le nouveau LAN est `192.168.10.0/24`, gateway `192.168.10.1`") | LAN, allowed |
| `10.0.0.0/24` | `vpngate/ansible/roles/wireguard/defaults/main.yml:19` (`wg_easy_default_address: "10.0.0.x"`) | WireGuard clients, allowed |
| `192.168.10.1/32` | same spec `:7` and `:19` (operator box, gateway) | **denied**: it forwards Internet :443 (`caddy/ansible/group_vars/caddy/all/main.yml:64-65`); if it source-NATs forwarded traffic, Internet clients would appear as `.1` |

- wg-easy (`vpngate/ansible/roles/wireguard/templates/docker-compose.yml.j2`) sets no
  `WG_POST_UP`, so its default masquerade applies (upstream wg-easy v14 behaviour, not verified
  here): VPN clients most likely reach Caddy as `192.168.10.50` (vpngate), which is inside the
  LAN range. `10.0.0.0/24` is kept for the non-NAT case. S3 records the `remote_ip` Caddy sees for
  a VPN client and for the external test.
- `remote_ip` (peer address), not `client_ip`: Caddy has no `trusted_proxies` configured
  (`Caddyfile.j2` has no `servers` block), so headers cannot spoof the source.

### 9.2 Changes

```yaml
# pihole/ansible/group_vars/pihole/all/main.yml → pihole_local_records
- ip: 192.168.10.70
  domain: litellm.internal

# caddy/ansible/group_vars/caddy/all/main.yml → caddy_backends
- name: litellm
  domain: litellm.internal
  upstream: http://192.168.10.217:4000   # laptop; plain HTTP like Open WebUI
  tls_internal: true
  tls_insecure_skip_verify: false
  allowed_remote_ips: ["192.168.10.0/24", "10.0.0.0/24"]   # LAN + WireGuard (§9.1)
  denied_remote_ips: ["192.168.10.1/32"]                    # operator box, forwards Internet :443
```

Generic, opt-in addition to `caddy/ansible/roles/caddy/templates/Caddyfile.j2`, rendered before
`reverse_proxy` (Caddy orders `respond` before `reverse_proxy`, as the existing
`restrict_admin_lan` block relies on, `Caddyfile.j2:26-36`):

```
{% if backend.allowed_remote_ips | default([]) | length > 0 %}
	# Whole vhost restricted to these sources; anything else gets 403 before the upstream.
	@{{ backend.name }}_outside {
		not remote_ip {{ backend.allowed_remote_ips | join(' ') }}
	}
	respond @{{ backend.name }}_outside "Forbidden" 403
{% endif %}
{% if backend.denied_remote_ips | default([]) | length > 0 %}
	@{{ backend.name }}_denied remote_ip {{ backend.denied_remote_ips | join(' ') }}
	respond @{{ backend.name }}_denied "Forbidden" 403
{% endif %}
```

Backends without these keys render byte-identically (S3 check: rendered Caddyfile diff limited to
the `litellm.internal` block). Docs: `caddy/README.md` field table, `docs/adr/caddy.md` (new ADR
entry for per-backend source restriction + `litellm` in the `tls_internal` list; caveat that
Python clients need the Caddy root CA).

- Streaming (SSE) passes through Caddy's default `reverse_proxy`.
- Deploy order: laptop loopback → laptop LAN (§7 step 7) → pihole `--tags pihole` → caddy
  `--tags caddy` (homelab deploys are owner decisions).

### 9.3 AC3 checks (positive and negative)

```bash
# laptop filter
ssh caddy-70 curl -s -o /dev/null -w '%{http_code}\n' http://192.168.10.217:4000/health/readiness   # 200
ssh dns-71   curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://192.168.10.217:4000/              # 000 (timeout)
# LAN client and VPN client
curl -s -o /dev/null -w '%{http_code}\n' https://litellm.internal/ui/                    # 200
# external source (mandatory, A2 revised): a host outside the LAN, VPN off (e.g. phone tethering),
# PUBLIC_IP = the box's public address, provided by the owner at test time, not written to the repo
curl -sk -o /dev/null -w '%{http_code}\n' --resolve litellm.internal:443:"$PUBLIC_IP" \
  https://litellm.internal/health/liveliness                                              # 403
curl -sk -o /dev/null -w '%{http_code}\n' --resolve litellm.internal:443:"$PUBLIC_IP" \
  https://litellm.internal/ui/                                                            # 403
```

- Peer observation (review-2 reservation). The current template has no access log, and the
  service journal alone does not show a request's `remote_ip`, so S3 adds a **temporary,
  per-vhost, filtered** access log, opt-in per backend (`access_log: true`, default false, other
  vhosts render unchanged):

  ```
  {% if backend.access_log | default(false) %}
  	log {
  		output stderr          # systemd → journald (apt Caddy, unit `caddy`)
  		format filter {        # JSON under systemd (stderr is not a TTY)
  			request>headers delete   # Authorization, x-api-key, cookies: never logged
  			request>uri delete       # path + query string (a key may sit in a query)
  			resp_headers delete
  		}
  	}
  {% endif %}
  ```

  Caddy's access log never contains request or response bodies, and the remaining fields are
  `request.remote_ip`, `remote_port`, `client_ip`, `method`, `host`, `proto`, `status`, `duration`,
  `size`, TLS metadata. The deploy keeps the role's `caddy validate` gate
  (`caddy/ansible/roles/caddy/tasks/main.yml:81`). Requests answered by `respond 403` are logged
  too. Read it during the test window:
  `ssh caddy-70 'sudo journalctl -u caddy --since "-10 min" -o cat' | jq -rc 'select(.request.host? == "litellm.internal") | [.request.remote_ip, .status] | @tsv'`
  and record the peer for: a LAN client, a VPN client, the external test. After the test,
  `access_log` goes back to false and Caddy is redeployed (owner decision to keep it instead;
  the filter makes it non-secret, it still records client IPs).
- Stop conditions: the external request must show a `403` **and** a logged peer that is outside
  the allowed ranges or `192.168.10.1`. A timeout or TLS error is not a pass (it proves nothing
  about the matcher). If the logged peer for the external request is a LAN address other than
  `.1`, stop: the restriction is insufficient and the exposure is withdrawn (Caddy entry removed).
- A LAN client that hairpins through the public address appears as `.1` and is denied; internal
  DNS (Pi-hole → .70) keeps the direct path, so this is expected.
- §8.3 negative tests repeated through `https://litellm.internal` from a LAN client.
- Owner logs into `https://litellm.internal/ui` from the LAN (Definition of Done).

## 10. Reconciliation with the homelab LXC plan

| | Laptop (this mission) | LXC plan (proposal) |
|---|---|---|
| Host | laptop .217, off when away (Caddy 502) | `litellm-72`, always on |
| Consumers | owner's tools, local Ollama models | Hermes profiles, budgets, virtual keys |
| Install | Docker, pinned image, Ansible `laptop-bootstrap` | native `uv tool`, Terraform + Ansible `homelab` |

Both claim `https://litellm.internal`. Clients bind to the name, so the name is what must stay
stable. Recommendation (A1): the laptop takes `litellm.internal` now (owner's explicit request);
the LXC plan stays a proposal and gets a note: if it is built, it either migrates this DB
(`pg_dump`, same salt key) and Caddy's upstream moves from `.217:4000` to `.72:4000` (one line),
or it uses another name. Ollama models only work on the laptop instance. Hermes should not
depend on a laptop-hosted endpoint for always-on work. The agent does not edit the untracked
plan in the homelab main checkout; the owner amends it.

## 11. Checks (S2), including review-1 and review-2 reservations

Static:

- `.venv/bin/ansible-lint`, `.venv/bin/yamllint .`, `ansible-playbook playbook.yml --syntax-check`
  (dummy vault file, §4.1 of the workflow doc); `pre-commit run --files <changed>` (gitleaks,
  vault check); shellcheck/shfmt on the backup and rollback scripts.
- Stub rehearsals of both scripts kept as a repository test (test doubles for `docker`, `curl`,
  `direnv`, `cp`, `sha256sum` in `PATH`, as in §6/§7): every case listed there, run in CI-free
  `make` target or by hand before the VM cases.
- `no_log: true` on **every** task that sees a secret or registered facts derived from one:
  the secret asserts (not `quiet: true` alone), `docker_container_info` results, the version
  assert that reads container facts, the db and app containers. Grep check in S2:
  every task referencing `litellm_(master|salt|db|ui)_` or `litellm_provider_env` carries `no_log`.
- The `docker_port_filter` imports pass the **complete** parameter set (`name`, `chain`, `label`,
  `owner_role`, `container_name`, `bind_address`, `host_port`, `container_port`,
  `allowed_sources`, `container_info_no_log: true`), mirroring `roles/portainer/tasks/main.yml:47`.
- DB major-version check tied to the adopted data dir: before starting `litellm-db`, read
  `PG_VERSION` from the volume (`docker run --rm --pull never --network none -v <vol>:/d:ro
  --entrypoint cat <db image> /d/PG_VERSION`, `check_mode: false`, `changed_when: false`) and
  assert it equals the image major (`litellm_db_version.split('.')[0]`) when the file exists
  (fresh volume: no file, no check).
- Open WebUI/Portainer rendered filter files unchanged (no template edit).

Smoke VM (`make smoke-replay TAGS=litellm`):

1. Fresh volume, loopback: run twice, second `changed=0`; readiness 200, `db: connected`.
2. Refusal with a concurrent mount: start a plain `postgres` container (pinned image) that
   **actively mounts** the volume, run the role → fails at preflight, nothing started; remove it.
3. Adoption: volume initialised by that stopped container with the stub DB password → role run
   adopts it, readiness `db: connected`.
4. Backup script against a compose-like pair on the VM (fixture `/opt/litellm` mirroring the
   laptop: same compose project, container and volume names, dummy `.envrc` with stub values,
   direnv installed on the VM): `BACKUP_OK`, then failure injection (e.g. read-only backup dir,
   and a failure at the `SHA256SUMS` step, e.g. a pre-existing read-only `SHA256SUMS.partial`
   directory) → `ABORT … VERIFIED running`, pair running. Recovery-failure branch on Docker: rename
   the fixture DB container (`docker rename`) while the script is in the cold-archive step, so the
   abort's `docker start` fails → `automatic recovery FAILED`, owner action printed, no claim of
   recovery; then rename it back. The other recovery-failure cases stay covered by the stub
   rehearsal.
5. Restore into a fresh volume from the cold archive and from the dump (§6 restore paths) →
   readiness `db: connected`, counts equal.
6. Exposure: `litellm_bind_address=0.0.0.0`, `litellm_allowed_sources=[<VM host-side IP>]` →
   filter present, chain listed; back to loopback → filter absent.
7. Persistence: `sudo systemctl restart docker` and a VM reboot → `litellm-firewall.service`
   active, chain present before the port is published, both containers back (`unless-stopped`),
   readiness 200.
8. Rollback rehearsals (§7 `litellm-rollback.sh`, review-2 F5), each from a fresh fixture after
   a `BACKUP_OK`, each ending in `ROLLBACK_OK`, compose pair running, readiness `db: connected`,
   counts equal to `counts-before.txt`:
   - R1 failure right after the step-3 rename (old containers stopped, still present);
   - R2 step-3 partial: rename done, app container removed, DB container and `litellm_default`
     left (simulate by running only the first `docker rm` of the pair);
   - R3 after old-container removal, role failing before any managed container (empty master key
     in the VM stub vars → the role's assert fails);
   - R4 after managed DB creation, before managed app creation (inject an app failure after the
     DB is healthy, e.g. a non-existent local app image reference with `pull: never` on the VM);
   - R5 both managed containers running (success path, then rollback: app stopped first, DB
     stopped with timeout, removal verified before compose starts);
   - R6 re-run on an already recovered stack → `ROLLBACK_OK`, nothing changed;
   - hard-stop checks: an extra running container on the volume, differing compose files →
     `ROLLBACK_FAILED` with the named cause, nothing started.
9. §8.3 negative tests on the VM (dummy keys are enough: all expected codes are auth failures).

Laptop (owner go): `--check` alone (no `--diff`: the role handles secrets), then §7.
Provider calls are not testable on the VM; they are part of §7 step 1 and 5 (owner).

## 12. Owner decisions

Recorded in `mission.md` (2026-11-28, revised 2026-11-29):

| ID | Decision | Effect on this design |
|---|---|---|
| A1 | Laptop serves `litellm.internal`; LXC plan amended later by the owner | §10 |
| A2 (revised 2026-11-29) | Restrict `litellm.internal` to LAN/VPN; 403 for everything else; external negative test mandatory | §8.1, §9 (Caddy per-backend source restriction in S3), §9.3 |
| B1+B2+B3 | Owner copies secrets pass → vault; config rendered from group_vars; tag + digest | §4, §5 |
| C1+C2+C3 | Adopt `litellm_pgdata` with a validated cold backup first; neutralise compose **before** the managed DB starts (pilot, after review-1); no upgrade during cutover | §6, §7 steps 2–3 |

Pilot decisions on review-1: F1 → §6/§7 hard gates; F3 → §8.2/§8.3; F4 → §5.

Owner decision S1-CAP (2026-11-29, after review-2): correct without a third design review; the
pilot checks this revision, Codex verifies the rollback in the S2 review with failure rehearsals
(§11 smoke 4 and 8).

Remaining owner choices, at execution time only (no design blocker):

- **D1 Docs endpoints.** Recommendation: role sets `NO_DOCS`, `NO_REDOC`, `NO_OPENAPI` to `true`
  (role default `litellm_disable_api_docs: true`). Alternative: keep Swagger at `/` for the owner.
  Consequence: the recommendation removes API recon pages from the LAN; Swagger is then only
  available by flipping the variable.
- **D2 Public IP for the external test.** The owner provides it at S3 test time; it is not
  written in either repository.
