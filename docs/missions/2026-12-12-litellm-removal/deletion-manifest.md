# Deletion manifest — mission 2026-12-12-litellm-removal (step C0)

Written at C0 outside the repo (`../litellm-removal-c0/`) because the branch-guard hook
refused the main checkout on `main`; copied here in C1. Confirmed by the owner at G1
(mission.md, D-LB-LITELLM-G1) with every recommended option.

Inventory taken 2026-12-12, read-only. Nothing was deleted, stopped, edited or committed.
Sources: live laptop (docker, systemctl, `sudo -n iptables -S` read-only, ss, ls) and
`origin/main` = `18f8f6b` (equal to `git ls-remote origin refs/heads/main`, no fetch done).
Delegation: none; every check below was run directly by the executor (the inventory was a
handful of commands, a subagent would not have saved cost).

Scope follows D-LB-LITELLM-RM: no pg_dump, trash litellm-terraform, remove
LiteLLM-specific pass entries but keep provider keys, homelab untouched.

Gate G1: items marked IRREVERSIBLE cannot go to the trash. Confirming this manifest
confirms their destruction.

## 1. Live laptop — Docker

| ID | Item | Exact identifier | Proof nothing else uses it | Removal command | sudo |
|---|---|---|---|---|---|
| H1 | container | `litellm` (12239fa72a15), image `ghcr.io/berriai/litellm@sha256:316c6ca078b508527a05db43293262aef49b13b1e018259c7628bfc9f5c25799` (id `sha256:bdcfce255771ffe87c4bdcf8ec1517d418da9a2f2f2fab98dc4a3a253501c1d1`), restart `unless-stopped`, publishes `0.0.0.0:4000->4000`, bind mount `/etc/litellm/config.yaml -> /app/config.yaml`, network `litellm` | LiteLLM itself. Open WebUI is not wired to it: `openai.api_base_urls = ["https://api.openai.com/v1"]`, no config value contains `4000` or `litellm` (webui.db read-only); no compose project owns it (`docker compose ls -a` lists only github-action-labs); no established connection on :4000 | `docker rm -f litellm` | no (docker group) |
| H2 | container | `litellm-db` (84dcbfc86475), image `postgres@sha256:81e77a4833487b8132fe4b00bedd39dc3f74b8641e387f19312a48f7de218c2e` (id `sha256:3cbd775daa28461ef484ed88ca1e5a5a72ff126e196deeebce6fec764edf1200`), volume `litellm_pgdata_v2`, network `litellm` | Only peer on network `litellm` is `litellm`; nothing else mounts its volume | `docker rm -f litellm-db` | no |
| H3 | volume (IRREVERSIBLE) | `litellm_pgdata_v2`, created 2026-12-08, no labels | `docker ps -a --filter volume=litellm_pgdata_v2` → `litellm-db` only | `docker volume rm litellm_pgdata_v2` (after H2) | no |
| H4 | volume (IRREVERSIBLE) | `litellm_pgdata`, created 2026-11-16, labels `com.docker.compose.project=litellm`, `com.docker.compose.volume=pgdata` | `docker ps -a --filter volume=litellm_pgdata` → empty | `docker volume rm litellm_pgdata` | no |
| H5 | network | `litellm` (c9bb67489e12, bridge `br-c9bb67489e12`), no labels | `docker network inspect litellm` → containers `litellm`, `litellm-db` only | `docker network rm litellm` (after H1, H2) | no |
| H6 | image | `ghcr.io/berriai/litellm@sha256:316c6ca078b508527a05db43293262aef49b13b1e018259c7628bfc9f5c25799`, untagged, id `sha256:bdcfce255771ffe87c4bdcf8ec1517d418da9a2f2f2fab98dc4a3a253501c1d1` | Only container on image id `bdcfce255771` is `litellm` (per-container `docker inspect .Image`) | `docker rmi sha256:bdcfce255771ffe87c4bdcf8ec1517d418da9a2f2f2fab98dc4a3a253501c1d1` (after H1) | no |
| H7 | image | `ghcr.io/berriai/litellm:main-stable` = `ghcr.io/berriai/litellm@sha256:11175975a3093e05e92faee2fe2fe3412a3ae2fcaa849eb0fe25d5f0d8bcb2e9`, id `sha256:42e1c6fec81cc79663031f37de0a53d3769f4b861d49c8892f4d5a5ef7396ed0`, 1.32 GB (compose era) | No container on image id `42e1c6fec81c` | `docker rmi ghcr.io/berriai/litellm:main-stable` | no |
| H8 | image (optional) | `postgres:16-alpine` = `postgres@sha256:81e77a4833487b8132fe4b00bedd39dc3f74b8641e387f19312a48f7de218c2e`, id `sha256:3cbd775daa28461ef484ed88ca1e5a5a72ff126e196deeebce6fec764edf1200`, 295 MB | Only container on `3cbd775daa28` is `litellm-db`. Not LiteLLM-exclusive in intent: `~/Workspace/07-local/semaphore/docker-compose.yml` and `~/Workspace/01-projets/tipunchlabs/mo-kreyol-platform/docker-compose.yml` reference `postgres:16-alpine` (not running; they would re-pull) | `docker rmi postgres:16-alpine` (after H2) | no |

Not LiteLLM, kept: `postgres:17` (07f76768a0c9, no container uses it, not referenced by the litellm role), every other container, volume and network listed by docker.

## 2. Live laptop — host files, systemd, firewall

| ID | Item | Exact identifier | Proof nothing else uses it | Removal command | sudo |
|---|---|---|---|---|---|
| H9 | config dir | `/etc/litellm/` (root:root 755) holding `config.yaml` (root 644, 321 B) | Only bind mount is container `litellm` (H1); no other unit or script references it | `sudo trash /etc/litellm` (root's trash, recoverable) | yes |
| H10 | systemd unit | `/etc/systemd/system/litellm-firewall.service` (enabled, active exited), `Before=docker.service`, `PartOf=docker.service`, `[Install] RequiredBy=docker.service` | "Ansible managed (role litellm)"; OPEN-WEBUI and PORTAINER have their own units | see sequence C2-b | yes |
| H11 | enable link | `/etc/systemd/system/docker.service.requires/litellm-firewall.service` → H10 | Created by `systemctl enable` of H10; the open-webui and portainer links in the same dir are separate files | removed by `systemctl disable litellm-firewall.service` | yes |
| H12 | filter script | `/usr/local/sbin/litellm-firewall` (root 755, 1341 B) | Only `ExecStart` of H10 | `sudo trash /usr/local/sbin/litellm-firewall` | yes |
| H13 | iptables chain | `LITELLM-INGRESS` (filter): `-A LITELLM-INGRESS -s 192.168.10.70/32 -j RETURN`, `-A LITELLM-INGRESS -p tcp -m conntrack --ctorigdstport 4000 --ctreplsrcport 4000 -j DROP` | Only reference is the DOCKER-USER jump H14 (`iptables -S` lines 15, 64, 92, 93); no ip6tables rule; nat/mangle/raw have no LITELLM rule. Backend is `iptables v1.8.11 (nf_tables)`: the 2 hits of `nft list ruleset` (jump at line 4, `chain LITELLM-INGRESS` at line 8, table `ip filter` managed by iptables-nft) are these same objects, not extra rules; remove them through `iptables` only | `sudo iptables -w -F LITELLM-INGRESS && sudo iptables -w -X LITELLM-INGRESS` | yes |
| H14 | iptables jump | `-A DOCKER-USER -m conntrack --ctstate DNAT --ctdir ORIGINAL -j LITELLM-INGRESS` (2nd of 3 rules) | Sibling jumps to `OPEN-WEBUI-INGRESS` and `PORTAINER-INGRESS` must stay; delete matches the exact rule spec, never a position | `while sudo iptables -w -C DOCKER-USER -m conntrack --ctstate DNAT --ctdir ORIGINAL -j LITELLM-INGRESS; do sudo iptables -w -D DOCKER-USER -m conntrack --ctstate DNAT --ctdir ORIGINAL -j LITELLM-INGRESS; done` | yes |
| H15 | docker NAT rule | `-A DOCKER ! -i br-c9bb67489e12 -p tcp -m tcp --dport 4000 -j DNAT --to-destination 172.20.0.3:4000` | Owned by Docker for H1's port mapping | disappears with `docker rm -f litellm`; verify only | no |
| H16 | listener | one listener `0.0.0.0:4000`, process `docker-proxy` pid 4743 (`sudo ss -ltnp 'sport = :4000'`) | Published port of H1. `supabase_realtime_good-points` shows an unpublished container port `4000/tcp`: not a host listener, not a hit for AC3 | disappears with H1; verify `sudo ss -ltnp 'sport = :4000'` empty | no |
| H17 | `/opt/litellm` | absent (`ls: cannot access '/opt/litellm'`). Already in root's trash: `/root/.local/share/Trash/files/litellm` (trashinfo `Path=/opt/litellm`, `DeletionDate=2026-12-03T18:02:12`) | compose-era dir, no consumer | optional: purge that root trash entry (`sudo trash-rm /opt/litellm`, as root) | yes |
| H18 | compose-era backup | `~/backups/litellm/20261130-101518/` (12 MB, mode 700): `litellm.dump` (418027 B, pg dump), `pgdata.tar.gz` (11745296 B), `SHA256SUMS`, `counts-*.txt`, `opt-litellm/` (copy of the old `/opt/litellm`: `.env` empty, `.envrc`, `config.yaml`, `docker-compose.yml`, `tutoriel-liteLLM.md`, `Untitled.md`). Written by `bin/litellm-cutover-backup.sh` (`$HOME/backups/litellm`) | Consumed only by `bin/litellm-rollback.sh` (removed in C1). Holds old DB content incl. old virtual keys | `trash ~/backups/litellm` (sibling `~/backups/keepassxc`, `~/backups/open-webui` kept) | no |
| H19 | smoke VM (libvirt) | domain `smoke-litellm-admin-invite_default` (shut off, UUID `18e603ff-070e-41b2-b3cc-d0a3c5b6c880` = W2's `test/smoke/.vagrant/machines/default/libvirt/id`), disk `/var/lib/libvirt/images/smoke-litellm-admin-invite_default.img` (6.1 GB) | Owned by worktree W2's Vagrant state; no other worktree points to it | from W2 before trashing it: `make smoke-down` (vagrant destroy; needs approval per repo rules), which also removes the disk | no (libvirt group) |
| H20 | smoke VM (libvirt, orphan) | domain `smoke-litellm-local_default` (shut off, UUID `75920a6d-bc39-4bb1-a5f2-78e27b7bf327`), disk `/var/lib/libvirt/images/smoke-litellm-local_default.img` (6.2 GB, root-owned) | Its worktree (`litellm-local`) no longer exists; no `.vagrant` dir points to it | IRREVERSIBLE: `virsh -c qemu:///system undefine smoke-litellm-local_default --remove-all-storage` | no (libvirt group) |
| H21 | libvirt logs | `/var/log/libvirt/qemu/smoke-litellm-{local,admin-invite,bare-gateway}_default.log` (bare-gateway domain already gone) | logs only | optional: `sudo trash` them | yes |

No crontab entry or systemd timer mentions litellm. No user-level unit. Sweep used: `sudo find / -xdev -iname '*litellm*'` (excluding /var/lib/docker, ~/Workspace, Typora, trash, caches) and `sudo grep -rIl -i litellm /etc`; every runtime hit is listed above. `trash` is `/usr/bin/trash`, so `sudo trash` works. `/usr/local/sbin/open-webui-firewall` and `portainer-firewall` are kept.

### Required C2 order (host)

- C2-a Containers first, firewall last: removing the chain while `litellm` still publishes `0.0.0.0:4000` would open the port to the LAN. Order: H1, H2, then H5, H3, H4, H6, H7, (H8), then H9, H18. H19 is done in C4 before W2 is trashed; H20, H17 purge and H21 per G1.
- C2-b Unit, following `roles/docker_port_filter/tasks/absent.yml`: `sudo systemctl disable litellm-firewall.service` FIRST (removes H11, so Docker no longer Requires it), then `sudo systemctl stop litellm-firewall.service`, then trash H10 and H12, then `sudo systemctl daemon-reload`. Stopping before disabling would stop `docker.service` (Requires= propagation; warning in the unit file).
- C2-c Firewall: H14 then H13, as in `absent.yml`.
- Before/after evidence: `docker ps -a`, `docker volume ls`, `docker network ls`, `docker image ls -a`, `sudo iptables -w -S DOCKER-USER`, `sudo iptables -w -S OPEN-WEBUI-INGRESS`, `sudo iptables -w -S PORTAINER-INGRESS`, `ss -ltn`, `systemctl list-unit-files | grep -i litellm`, `docker inspect -f '{{.State.Health.Status}}' open-webui`.
- sudo: `sudo -n true` succeeded in this session, so per A6 the executor can run root steps non-interactively; a single reviewed script remains the fallback.

## 3. Repository (origin/main 18f8f6b) — for C1 on branch chore/remove-litellm

Delete (whole files, all LiteLLM-only):

- `roles/litellm/` — `README.md`, `defaults/main.yml`, `meta/main.yml`, `tasks/main.yml`, `templates/config.yaml.j2`, `vars/main.yml`
- `bin/litellm-check.sh`, `bin/litellm-cutover-backup.sh`, `bin/litellm-rollback.sh`
- `test/litellm/` — `run-check-tests.sh`, `run-rehearsals.sh`, `bin/{cp,curl,direnv,docker,pgrep,sha256sum,sleep}`, `check-bin/{curl,docker,sudo,systemctl}`

Edit (shared files, remove the LiteLLM parts only):

- `roles/bootstrap/tasks/main.yml` lines 155-166: comment block + `include_role` `litellm` (tags `litellm`, `never`).
- `group_vars/all/vars.yml` lines 37-57: LiteLLM block (aliases `litellm_*` of `vault_litellm_*`, volume name, bind address, allowed sources, env-credential flag). Encrypted `vault_litellm_*` values stay in the owner's vault (decision 3).
- `test/smoke/Vagrantfile` lines 71-75: dummy `vault_litellm_*` stubs.
- `Makefile` line 38 (`play-litellm` in `.PHONY`), line 50 (`TAGS := litellm`), line 63 (`play-litellm` target), lines 66-68 (`litellm-check` target).
- `README.md` line 29 (tree entry `litellm/`), line 117 (tag row `litellm`).
- `CLAUDE.md` line 72 (tag tree `litellm (litellm, never)`), lines 107-115 (role description), line 116 (`docker_port_filter` "imported by `open_webui`, `portainer` and `litellm`" → drop `litellm`).
- `BACKLOG.md` lines 143-151 (section "LiteLLM — old volume `litellm_pgdata` kept for rollback": close it, volume removed in C2), lines 158-160 (Ollama note: drop "LiteLLM reaches it through `host.docker.internal`"; the mission name must be reworded for the git grep check to pass).
- `docs/guide-smoke-test-vagrant.md` lines 222-254: `litellm` in the role list, the `2026-11-28-litellm-local/report.md` reference and the `--tags litellm` example (switch to `open-webui`/`portainer`).

Keep:

- `roles/docker_port_filter/` (no LiteLLM mention in it; imported by `roles/open_webui/tasks/main.yml` lines 35, 87 and `roles/portainer/tasks/main.yml` lines 49, 157).
- `docs/missions/*litellm*` (assumption A1).
- CI and hooks: no reference to `litellm` or `test/litellm` in `.github/`, `.pre-commit-config.yaml`, lint configs or `bin/check_make_venv_tools.sh` (git grep empty), so no CI edit is needed.

Acceptance check for C1: `git grep -il litellm -- . ':!docs/missions'` returns nothing.

Not in the repo, in the main checkout (untracked, off-limits for this mission; listed for the owner): `audit-litellm.md` (21448 B, not on origin/main), and untracked mission files under `docs/missions/2026-11-28-litellm-local/`, `2026-12-08-litellm-cleanup/`, `2026-12-12-litellm-removal/`.

## 4. Worktrees and branches (C4)

All six local LiteLLM branches are ancestors of origin/main (`git merge-base --is-ancestor <b> origin/main`), and so are the four remote ones (`ls-remote` SHAs checked).

| ID | Item | Identifier | Proof / state | Removal command |
|---|---|---|---|---|
| W1 | worktree | `/home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-groq-drop-params`, branch `fix/litellm-groq-drop-params` @ `b3ee08f` | branch merged (ancestor). Untracked, not on origin/main: `docs/missions/2026-12-07-litellm-groq-drop-params/review-1.md`, `review-brief-1.md`. Ignored: `.venv/` only (no `.vagrant`, no smoke VM) | `trash /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap/.worktrees/litellm-groq-drop-params` then `git worktree prune` |
| W2 | worktree | `/home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap-worktrees/litellm-admin-invite`, branch `docs/litellm-admin-invite` @ `dcd524d` | merged (PR #79, ancestor). Untracked, not on origin/main: `docs/missions/2026-12-08-litellm-admin-user/review-3.md`, `review-brief-3.md`. Ignored: `.venv/`, `test/smoke/.vagrant/` (live smoke VM H19) | after H19: `trash /home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap-worktrees/litellm-admin-invite` then `git worktree prune` |
| B1 | local branch | `fix/litellm-groq-drop-params` b3ee08f | ancestor; remote branch already deleted (absent from `ls-remote`), stale tracking ref `origin/fix/litellm-groq-drop-params` | `git branch -d` (after W1); `git branch -dr origin/fix/litellm-groq-drop-params` |
| B2 | local + remote | `docs/litellm-admin-invite` dcd524d | ancestor | `git branch -d` (after W2); `git push origin --delete docs/litellm-admin-invite` |
| B3 | local + remote | `docs/litellm-bare-gateway-laptop` 6f134f5 | ancestor | `git branch -d`; `git push origin --delete docs/litellm-bare-gateway-laptop` |
| B4 | local + remote | `feat/litellm-bare-gateway` 2063dc6 | ancestor | `git branch -d`; `git push origin --delete feat/litellm-bare-gateway` |
| B5 | local + remote | `feat/litellm-local` 52bc65f | ancestor | `git branch -d`; `git push origin --delete feat/litellm-local` |
| B6 | local only | `docs/audit-litellm` e5ddb31 (no upstream) | ancestor | `git branch -d docs/audit-litellm` |

Other worktrees (keepassxc-ppa, open-webui-0-13-5, open-webui-closeout, portainer) are not touched. Remote pushes use the `github-xgueret` alias (verified in `git remote -v`).

## 5. Outside the repo (C3)

| ID | Item | Identifier | Proof / notes | Removal command |
|---|---|---|---|---|
| X1 | project folder | `~/Workspace/02-infrastructure/local/litellm-terraform` (20 MB, local git repo on `main` @ `c62c47d`, no remote) | Local-only history: trashing it removes the only copy of its git history. Contains `terraform.tfstate` (50305 B) and `.backup` (42050 B), which hold virtual key material: they stay in `~/.local/share/Trash` until the trash is emptied. Untracked: `docs/missions/2026-12-10-family-virtual-keys/review-1.md`, `review-brief-1.md`. No `terraform destroy` needed: the gateway and its DB are destroyed in C2 | `trash ~/Workspace/02-infrastructure/local/litellm-terraform`; pilot removes it from the AMW registry |

Pass store `~/.password-store` (not a git repo: no history; `pass rm` is final). Names come from file names; `pass` was not run and no value was read.

| ID | Entry | Class | Consumers found | Action |
|---|---|---|---|---|
| P1 | `litellm/master_key` | LiteLLM-specific | litellm-terraform `.envrc` (TF_VAR_litellm_api_key) | remove |
| P2 | `litellm/salt_key` | LiteLLM-specific | none found | remove |
| P3 | `litellm/postgres_password` | LiteLLM-specific (db) | none found | remove |
| P4 | `litellm/ui_password` | LiteLLM-specific | none found | remove |
| P5 | `litellm/keys/personal` | virtual key | litellm-terraform `.envrc` | remove |
| P6 | `litellm/keys/personal-claude` | virtual key | litellm-terraform `.envrc` | remove |
| P7 | `litellm/keys/personal-deepseek` | virtual key | litellm-terraform `.envrc` | remove |
| P8 | `litellm/keys/personal-groq` | virtual key | litellm-terraform `.envrc` | remove |
| K1 | `litellm/anthropic_api_key` | provider key | litellm-terraform `.envrc` | KEEP (decision 3) |
| K2 | `litellm/deepseek_api_key` | provider key | litellm-terraform `.envrc` | KEEP |
| K3 | `litellm/groq_api_key` | provider key | litellm-terraform `.envrc` | KEEP |

Removal command: `trash ~/.password-store/litellm/<entry>.gpg` for P1-P8 (recoverable), or `pass rm litellm/<entry>` (final). Never `pass rm -r litellm`: K1-K3 live in the same folder. Family virtual keys are not in pass (only in the tfstate, X1).

Observed, not acted on:

- `~/Workspace/103-apprentissage/04-competences-ai/ai-learning/llm-engineering-master-ai-and-large-language-models/.envrc` line 15 exports `OPENAI_API_KEY` from pass entry `litellm/keys/formation`, which does not exist in the store. Already dangling; out of scope (A3).
- Vault: encrypted `vault_litellm_*` values in `group_vars/all/vault/main.yml` stay; the owner removes them (decision 3). The owner's uncommitted edit of that file was not opened.
- Homelab Caddy `litellm.internal` and DNS: kept (decision 4), will answer 502.
- Mentions of litellm in `~/.config/Typora/*` drafts, JetBrains metadata and herdr store: editor/history data, not runtime, not touched.
- `~/.local/share/laptop-bootstrap-agent/2026-12-07-litellm-groq-drop-params`, `2026-12-08-litellm-admin-user`, `2026-12-08-litellm-bare-gateway` (agent mission state, 96K/80K/596K): mission history like A1, kept unless the owner says otherwise.
- `~/.claude/projects/*litellm*` (6 Claude Code session dirs, incl. `-opt-litellm`): session history, not runtime, kept.
- Firefox site storage for `litellm.internal`, `docs.litellm.ai`, `models.litellm.ai`: browser data, not touched.

## 6. Decisions for G1

- G1-a Confirm destruction of volumes H3 and H4 (no dump, per decision 1).
- G1-b H8 `postgres:16-alpine`: remove (re-pullable, recommended) or keep.
- G1-c Untracked review files in W1, W2 and X1: let them go to the trash with their folder (recommended, recoverable) or copy them into this mission's `evidence/` first.
- G1-d P1-P8: `trash` the `.gpg` files (recommended, recoverable) or `pass rm`.
- G1-e Root-owned H9, H10, H12: `sudo trash` (root's trash, recoverable) is the default.
- G1-f H18 `~/backups/litellm` (compose-era dump with old keys): trash (recommended, consistent with decision 1) or keep.
- G1-g H20 orphan smoke VM `smoke-litellm-local_default` + 6.2 GB disk: undefine with storage (recommended, IRREVERSIBLE) or keep. H19 goes with W2 via `make smoke-down`, which needs owner approval under the repo rules.
- G1-h Optional: purge `/opt/litellm` from root's trash (H17) and trash the libvirt logs (H21).
- G1-i Manifest placement: this file could not be written into the mission folder (branch-guard on `main`).
