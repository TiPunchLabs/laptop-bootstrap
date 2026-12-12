# Mission 2026-12-12-litellm-removal — remove LiteLLM from laptop-bootstrap and from the laptop

Owner request 2026-12-12, verbatim: « mission laptop-bootstrap: (cadrer et planifier) retire la gestion de litellm de ce projet et fait un clean complet de litellm sur mon poste ».

Status: framed and planned. Nothing is executed until the owner answers decision D-LB-LITELLM-RM (grouped scope questions) and then confirms the C0 deletion manifest.

## Expected result

1. laptop-bootstrap no longer manages LiteLLM: role, bootstrap include, vars, scripts, tests, Makefile targets and docs are removed from `main` through a PR merged by the owner. Historical mission folders under `docs/missions/` are kept as history.
2. The laptop holds no LiteLLM runtime: no container, network, volume, image, config dir, systemd unit, iptables chain or leftover compose stack. Open WebUI and Portainer keep working, with their own firewall chains intact.
3. Leftover LiteLLM worktrees and branches of laptop-bootstrap are removed (merged or owner-approved only).
4. Items outside laptop-bootstrap follow the owner's answers to D-LB-LITELLM-RM: litellm-terraform project, pass and vault secrets, homelab Caddy/DNS route, final DB dump.

## Pilot inventory (read-only, 2026-12-12T16:20Z, to be re-verified in C0)

- Containers: `litellm` (image pinned by digest, port 4000 published on 0.0.0.0, mount /etc/litellm/config.yaml), `litellm-db` (postgres pinned, volume `litellm_pgdata_v2`). Both up.
- Volumes: `litellm_pgdata_v2` (live), `litellm_pgdata` (older compose stack). Network: `litellm`.
- Images: `ghcr.io/berriai/litellm:main-stable` (1.32 GB), `postgres:16-alpine`, plus the digest-pinned images in use. Check that no other container uses a postgres image before removing it.
- Host: `/etc/litellm/config.yaml`, `litellm-firewall.service` (enabled), iptables `LITELLM-INGRESS` chain with its DOCKER-USER jump. Possible leftover `/opt/litellm` compose dir (rollback script references it).
- Repo (origin/main `18f8f6b`): `roles/litellm/`, `roles/bootstrap/tasks/main.yml` include (tag litellm), `group_vars/all/vars.yml` lines 37-48 (vault aliases), `bin/litellm-check.sh`, `bin/litellm-rollback.sh`, `bin/litellm-cutover-backup.sh`, `test/litellm/`, `test/smoke/Vagrantfile`, Makefile `play-litellm`/`litellm-check`, README, CLAUDE.md, BACKLOG.md, `audit-litellm.md`. The shared `docker_port_filter` role stays (used by open-webui and portainer).
- Worktrees: `.worktrees/litellm-groq-drop-params` (fix/litellm-groq-drop-params), `laptop-bootstrap-worktrees/litellm-admin-invite` (docs/litellm-admin-invite, merged via PR #79).
- Main checkout: behind origin/main by 13 commits, owner's uncommitted edit of `group_vars/all/vault/main.yml`. Never touch that checkout or that file.
- Outside the repo: project `~/Workspace/02-infrastructure/local/litellm-terraform` (local tfstate, virtual keys personal + family, untracked review files); homelab Caddy vhost `litellm.internal` -> 192.168.10.217:4000 on origin/main, DNS resolves to 192.168.10.70; vault entries `vault_litellm_*`; pass entries used by litellm-terraform `.envrc`.

## Structuring assumptions

- A1 Historical `docs/missions/*litellm*` folders stay (history, not management).
- A2 Provider API keys (DeepSeek, Groq, Anthropic, etc.) are not revoked by this mission; revocation is the owner's call.
- A3 The litellm Python dependency of the course repo under `~/Workspace/103-apprentissage` is out of scope (a library, not the gateway).
- A4 No "absent" Ansible role is built: removal from the laptop is a one-off command sequence with before/after evidence (proportionality).
- A5 Order: the repo PR (C1) is prepared first; host cleanup (C2) runs after the owner confirms the manifest. A playbook run from an old checkout would redeploy LiteLLM only with `--tags litellm` (tag `never`), so the window is low risk; still, C2 is done after C1 is merged when possible.
- A6 Root actions (`/etc/litellm`, systemd unit, iptables) need sudo. If the executor cannot run sudo non-interactively, it writes one reviewed script and the owner runs it once (`! sudo bash <script>`).

## Steps

- C0 Inventory (read-only). Executor builds `deletion-manifest.md` in the mission folder from the live host and origin/main: each item with its exact identifier, proof that nothing else uses it (containers on the volume/network/image, other chains), and the removal command. Includes `/opt/litellm`, all litellm volumes, images, `docker network`, unit files, iptables rules, worktrees, branches (local and remote), and the items selected in D-LB-LITELLM-RM. Signals `LITELLM-RM C0 READY`.
- Gate G1 Owner confirms the manifest (volumes cannot go to the trash: deletion is irreversible).
- C1 Repo removal. New worktree from origin/main at `/home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap-worktrees/litellm-removal`, branch `chore/remove-litellm`. Remove everything listed above; keep `docker_port_filter`. Checks: ansible-playbook `--syntax-check`, ansible-lint/yamllint as the repo runs them, remaining tests (`make` targets), `git grep -i litellm` on tracked files returns nothing outside `docs/missions/`. Push the branch and open a PR. No merge.
- C2 Host cleanup after G1. Before/after evidence for each manifest item. Stop and remove containers, network, volumes, images, `/etc/litellm` (trash), unit disable + remove + daemon-reload, iptables chain and jump removal, `/opt/litellm` (trash). Verify Open WebUI health and the OPEN-WEBUI/PORTAINER chains unchanged, port 4000 closed.
- C3 Outside-repo items per D-LB-LITELLM-RM (litellm-terraform, secrets). Pilot updates the AMW registries itself (project entry, confirmed panes).
- C4 Worktrees and branches: remove the two litellm worktrees and their merged branches after ancestor checks; trash, never rm.
- C5 Codex review of the PR diff + host evidence, then report.md (Verdict, Version = PR head SHA). Owner merges the PR.

## Acceptance criteria

- AC1 Manifest exists, covers every live item, each with a "used by nothing else" proof (read the file).
- AC2 PR head: `git grep -i litellm` outside `docs/missions/` returns nothing; syntax-check and lint pass; `docker_port_filter` still present and used by open-webui/portainer.
- AC3 Host: `docker ps -a`, `docker volume ls`, `docker network ls`, `docker images` show no litellm item; `/etc/litellm` and `/opt/litellm` absent; `systemctl list-unit-files | grep litellm` empty; `iptables -S` has no LITELLM chain; nothing listens on :4000.
- AC4 Open WebUI healthy, its ingress chain and Portainer's unchanged (before/after diff of `iptables -S DOCKER-USER` limited to the litellm line).
- AC5 The two litellm worktrees and their merged branches are gone; no other worktree touched; owner's vault edit untouched.
- AC6 D-LB-LITELLM-RM items done as answered, with evidence.
- AC7 Codex review PASS or PASS_WITH_RESERVATIONS on the PR head and the host evidence.

## Limits and authorizations

- Authorized now: C0 read-only inventory. After the owner's answers: C1 (worktree, branch, commits, push, PR), C2 after G1, C3/C4 as answered.
- Not authorized: merge, any vault decryption, revoking provider keys, touching homelab hosts, touching the main checkout or the owner's vault edit, `rm` (use trash; `docker volume rm` only for volumes named in the confirmed manifest).
- Review cap: 2 correction cycles. Cost: no spending.
- Executor model economy: mechanical inventory and checks may go to a cheaper subagent; report lists delegations.
- Signals: `hc send t7j "LITELLM-RM <step> READY|DONE|BLOCKED <detail>"`.

## Decisions

- D-LB-LITELLM-RM (open, owner): grouped scope questions, see the AMW registry.

## Owner decision D-LB-LITELLM-RM (2026-12-12T16:40:57Z)

Verbatim: « D-LB-LITELLM-RM : ok pour tes 3 recommandations pour le 4 on garde car litellm sera deployé via dockhost dans mon homelab ».

- (1) No pg_dump: volumes destroyed without backup (after G1).
- (2) Trash `~/Workspace/02-infrastructure/local/litellm-terraform` (C3); the pilot removes it from the AMW registry.
- (3) Remove the LiteLLM-specific pass entries (master, salt, db, ui passwords, virtual keys); keep provider API keys. Vault aliases removed from code in C1; encrypted `vault_litellm_*` values stay in the owner's vault file (owner removes them).
- (4) Homelab `litellm.internal` Caddy route and DNS are KEPT: LiteLLM will be redeployed on the homelab dockhost. Out of scope; it answers 502 meanwhile. Do not touch the homelab.

## Gate G1 — owner decision D-LB-LITELLM-G1 (2026-12-12T17:22:58Z)

Verbatim: « D-LB-LITELLM-G1 : ok pour tes recommandations ». The deletion manifest (C0) is confirmed with every recommended option: H3/H4 volumes and H20 VM destroyed (irreversible); H8 removed; untracked review files go to the trash with their folders; P1-P8 trashed as .gpg files, K1-K3 kept; root files via sudo trash; H18 trashed; W2 `make smoke-down` approved; H17 root-trash purge and H21 logs trashed; local and remote LiteLLM branches deleted.
