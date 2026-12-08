# Mission 2026-12-08-litellm-bare-gateway — Provision a blank LiteLLM gateway with Ansible

Pilot: pilotage (AMW, terminal t2). Executor: separate Claude Code session (exec-litellm-bare). Reviewer: Codex.
Owner brief (French, verbatim, authoritative): `owner-brief.md`. Audit (read-only, commit e5ddb31): `audit.md`.
Project rules: `CLAUDE.md` (hard rules) and `docs/agent-workflow.md` (mission files, snapshot, evidence dir) apply,
except that reviews are routed by the pilot.

## Objective

`make play-litellm` yields a working LiteLLM gateway on PostgreSQL, reachable locally, ready to be configured through
its management API, with an EMPTY application catalogue (no model, alias, virtual key, app user). Models, aliases,
virtual keys and app rights belong to a later Terraform mission (out of scope: no Terraform here).

## Authorizations (owner brief §0, §2, §5, 2026-12-08)

- Repository: branch `feat/litellm-bare-gateway`, worktree `.worktrees/litellm-bare-gateway` (from origin/main e5ddb31,
  created by the pilot). Commit, push, open a PR: authorized. Merge: owner only.
- Smoke VM: `smoke-status`, `smoke-up`, `smoke-replay`, `smoke-ssh` allowed (`smoke-down` needs approval).
  Use it to prove AC1-AC5 from an empty volume before anything touches the laptop.
- Rebuild of the current LiteLLM install and temporary interruption of its clients: authorized by the owner. Old
  models and virtual keys are NOT migrated.
- Laptop apply: per project hard rules `make play-litellm` is run by the OWNER (needs the vault password and sudo).
  The executor prepares the exact commands. After the owner's run, the executor may, under owner brief §3/§5:
  run the filtered check (below), `docker restart litellm` once for AC5, and read-only inspections with filtered
  output (`docker ps`/`docker volume ls` with --format, `iptables -S LITELLM-INGRESS` counts, `systemctl is-active`).

## Design constraints (owner brief §1-§2)

- Keep `make play-litellm`, the pinned images (v1.109.1 + digest unless you find a blocking reason; state it), the
  bridge network, the volume/Postgres-major preflights, the DOCKER-USER filter (`LITELLM-INGRESS`,
  `litellm-firewall.service`) and the homelab access scope as they are today.
- Startup secrets only, via the existing vault aliases: DB connection, master key, salt key. Remove provider key
  injection (`litellm_provider_env`, ANTHROPIC/DEEPSEEK/GROQ env) and the model catalogue (`litellm_model_list`,
  aliases, per-model params) from role and `group_vars`. Vault entries are NOT edited or removed (the main checkout
  has an uncommitted owner change to the vault: never touch, read or stage it).
- Minimal `config.yaml`: master key reference, the DB-backed model storage switch supported by v1.109.1 (expected
  `general_settings.store_model_in_db: true`; confirm against the v1.109.1 source/docs via context7 or the pinned
  image, cite it), and only those global settings that serve startup, security or operation (decide each of
  `drop_params`, `num_retries`, `request_timeout`, `disable_env_credential_login`, API docs switches; document).
- New dedicated Postgres volume for the one-time rebuild (new name in group_vars); the old volume `litellm_pgdata`
  stays, detached, untouched (no removal task, no prune). Normal runs reuse the new volume. No purge, reset or
  secret-rotation mechanism.
- Legacy compose-cutover mechanisms (bin/litellm-cutover-backup.sh, bin/litellm-rollback.sh, the `never` tag, adopted
  volume comments): keep unless they block a fresh-volume deployment; adapt only those; say which.
- Filtered check: add a small repo script or make target (e.g. `make litellm-check`) that, on the laptop, obtains the
  master key WITHOUT displaying it (e.g. from the running container's environment into a shell variable, or the
  existing secrets mechanism), calls a protected read route with and without auth, the model list count, and the
  readiness route, and prints ONLY: HTTP status codes, booleans, counts, volume name in use, image digest match. No
  bodies, headers, env, `docker inspect` dumps, verbose traces. Tested on the smoke VM.
- Docs (`roles/litellm/README.md`): provision, check status, initial rebuild vs ordinary redeploy, rollback with the
  old volume, Terraform hand-off point (version, local endpoint, auth mechanism, DB model storage). Short notes on
  behaviour changes (old clients and keys stop working; provider keys no longer injected).

## Secret hygiene (owner brief §3) — applies to every command, output, file and message

No vault content, `pass`, `ansible-vault`, `make vault-*`, env dumps, full `docker inspect`, auth headers, raw
management-response bodies, verbose traces (`-vvv`, `curl -v`). No key, even partial, and no internal IP address or
host name in reports, PR text, commits or AMW messages (group_vars contains some: never quote them). Never ask the
owner to paste a secret. Ansible lint/syntax-check with the dummy vault password file (workflow doc). No `--diff`.
gitleaks hook never bypassed.

## Acceptance criteria

| AC | Criterion (owner brief §4) | Verification |
|---|---|---|
| AC1 | From the new empty volume, `make play-litellm` starts Postgres + LiteLLM; readiness OK | smoke VM run log (filtered), then owner's laptop run recap + check |
| AC2 | Protected management read route: 200 with auth, 401/403 without (not just health) | filtered check output, VM then laptop |
| AC3 | Authenticated read: 0 models; role creates no app resource; starts with no provider key | check output + role diff (no provider env) |
| AC4 | Effective config enables DB model storage for v1.109.1; method of verification stated | rendered config grep (boolean) + source citation; write test left to Terraform |
| AC5 | Second run `changed=0`; after `docker restart litellm`, same volume and authenticated read OK again | recap lines + check output |
| AC6 | Postgres has no published host port; LiteLLM filter active; exposure not widened; laptop-verified vs reverse-proxy-dependent stated | filtered `docker ps` ports, chain/unit status counts |
| AC7 | Repo checks pass (yamllint, ansible-lint, syntax-check, test/litellm, pre-commit); README covers the 4 topics | command outputs |
| AC-SAFE | Owner's local work preserved (main checkout snapshot unchanged: branch docs/audit-litellm, vault change, 1-line change in roles/litellm/tasks/main.yml, untracked audit); no secret shown; hooks not bypassed; old volume intact | snapshot before/after, volume listing |

## Plan

1. Inspect + snapshot of the main checkout (workflow doc §3). Confirm the DB-model-storage switch for v1.109.1.
2. Implement role/vars/template/docs/check script/tests in the worktree.
3. Smoke VM: empty volume → AC1-AC5 + AC6 (VM part) with the check script.
4. Repo checks (AC7). Commit, push, open PR (no merge). Write `report.md` (French, owner brief §5 contents) with
   AC1-AC6 split into "VM: verified" and "laptop: pending owner run", plus the exact owner command sequence:
   merge → in the main checkout, how to reach main without losing local work (do not do it yourself) → `make
   play-litellm` (rebuild) → executor check → second `make play-litellm` → restart + check.
5. Signal the pilot. After Codex PASS and the owner's laptop runs, complete the laptop column and finalize the report.

## Deliverable and signals

`report.md` in this folder (French): `Verdict:` and `Version:` (PR head SHA) lines, then the owner-brief §5 sections,
AC table with redacted proof, delegations (model economy: mechanical runs/parsing to Sonnet/Haiku, listed) and the
executor's own model. Evidence in `~/.local/share/laptop-bootstrap-agent/2026-12-08-litellm-bare-gateway/` (filtered
outputs only). Review cap 3.
`hc send t2 "REPORT READY laptop-bootstrap/2026-12-08-litellm-bare-gateway <sha>"` or `hc send t2 "BLOCKED litellm-bare <reason>"`.

## Addendum 1 — LiteLLM version check (owner, 2026-12-08T01:24:00Z, verbatim: « profiter de cette mission pour vérifier si il n'y a pas une nouvelle version disponible de litellm »)

- Check the latest stable LiteLLM release (primary sources: GitHub releases of BerriAI/litellm and the ghcr.io image
  tags; ignore rc/nightly/dev). Record: current pin v1.109.1, latest stable tag + date + digest, and release-note items
  relevant to this role (DB model storage, auth/master key, Postgres/Prisma migrations, health routes, breaking changes).
- If a newer stable exists: the fresh-volume rebuild is the cheapest moment to move. Implement the bump as ONE
  separate commit (tag + digest + any required role change), proven on the smoke VM with the same AC1-AC5 checks, so it
  can be dropped if the owner prefers to stay. Keep the Postgres major unless the new release requires otherwise.
- In report.md, add a short French section « Version LiteLLM » and a decision D-LITELLM-VERSION (stay on v1.109.1 /
  move to <latest>) with your recommendation and consequences. If no newer stable exists, say so with the source.

## State

- Phase: report (S1); laptop column pending the owner's run
- Branch / worktree: feat/litellm-bare-gateway (upstream to origin/main unset) / .worktrees/litellm-bare-gateway
- Base commit: e5ddb31
- Evidence dir: ~/.local/share/laptop-bootstrap-agent/2026-12-08-litellm-bare-gateway/ (filtered outputs only)
- Main-checkout snapshot baseline: main-tree-snap-baseline.txt in the evidence dir (excludes `.worktrees/`, the pilot's worktree area)
- Smoke VM: domain smoke-litellm-bare-gateway_default, driven from the host venv over SSH (docs/guide-smoke-test-vagrant.md: the VM's community.docker 3.7.0 lacks state: healthy / pull: missing)
- Reviewer: routed by the pilot
- Review cycle: 3 of 3 done (review-3 PASS_WITH_RESERVATIONS on 2063dc6)
- Next step: owner merges PR #78 (report, verdict PASS); D-LITELLM-VERSION settled by the merge (v1.112.3 running)

## Log

- 2026-12-08 inspect: snapshot taken; DB model storage switch confirmed in the v1.109.1 image (proxy_server.py:7195).
- 2026-12-08 implement: role, group_vars, template, check script, README, CLAUDE.md, BACKLOG.
- 2026-12-08 verify: VM found that a removed env variable stays in a restarted container; fixed with comparisons env strict. AC1-AC6 (VM part) verified, rollback rehearsed.
- 2026-12-08 incident: bin/check_make_venv_tools.sh run once without the dummy vault file; ansible-lint called the vault script, gpg failed (Cannot allocate memory), nothing decrypted or shown. All later runs through a wrapper that sets the dummy file.
- 2026-12-08 addendum 1: latest stable v1.112.3 found; bump as a separate commit.
- 2026-12-08 report: commits 0482493 (blank gateway) and 3c12c20 (v1.112.3), PR #77 opened, report.md written (PARTIAL, laptop pending).
- 2026-12-08 fix-1: F1 trace guard, F2 fail-closed check + 26 tests, F3 rollback in a separate worktree keeping litellm-check (+ --rollback); literal rollback rehearsed (git + VM). VM DNS workaround (resolvectl, VM only).
- 2026-12-08 fix-2: F2 curl exit status + list-typed fields (49 tests), F3 README = rehearsed separate-worktree rollback; literal rehearsal with hooks (git) and on the VM.
- 2026-12-08 laptop: PR #77 merged (f76087e), owner ran make play-litellm twice; executor: read-only verification, litellm-check PASS, restart + PASS, network status; 2nd-run recap not captured (AC5 changed=0 pending owner recap line).
- 2026-12-08 AC5: owner screenshot of the 2nd run (changed=0 failed=0, 17:15:01Z) transcribed in report §11; verdict PASS.
