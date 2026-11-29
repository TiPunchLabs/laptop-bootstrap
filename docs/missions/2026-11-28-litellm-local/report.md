# Report — 2026-11-28-litellm-local, step S2 (role implementation, no live change)

Verdict: PARTIAL (S2 code, static checks and stub rehearsals done and verified; the smoke VM cases, including the second-run `changed=0` part of AC1, could not run because another worktree's VM holds the shared VM name)
Version: commit 9362ec11710552a689a703ca7daca0c196222921 (branch feat/litellm-local, local only)
Commits: 6c53b11 docs(missions): add the S1 design (design.md sha256 ab3c577d…); 9362ec1 feat(litellm): add the litellm role and cutover scripts
Base: 4bdc83a (origin/main at worktree creation)

## Executive summary

- Objective (s2-brief.md): implement role `litellm` per design §4/§11, ship the §6/§7 scripts,
  docs, checks; no live change.
- Done:
  - role `roles/litellm`, wired as tag `litellm` + `never`, with `make play-litellm`;
  - vault aliases (names only) and the laptop settings in `group_vars/all/vars.yml`;
  - smoke vault stubs;
  - `bin/litellm-cutover-backup.sh` and `bin/litellm-rollback.sh`;
  - a 29-case stub rehearsal suite;
  - role README, plus README, CLAUDE.md and BACKLOG updates.
- Verified: yamllint, syntax-check, ansible-lint (production profile), pre-commit including
  gitleaks, shellcheck and shfmt, 29/29 rehearsals, and the rendered config.yaml semantically equal to
  `/opt/litellm/config.yaml`.
- Not done:
  - Smoke VM cases (§11 smoke 1–9). `vagrant up` refused because `smoke_default` already exists. It is running and belongs to the `portainer` worktree (`laptop-bootstrap-worktrees/portainer/test/smoke/.vagrant`). Not touched.
  - Real-host `--check`. The role needs the vault (pass), which agents never open, so it is listed for the cutover.
- Live system: untouched. No Ansible against the host, no container started or stopped,
  `/opt/litellm` only read (config.yaml, `api_key` fields masked during reading; they are
  `os.environ/<NAME>` references).

## Work performed

Created:

- `roles/litellm/{defaults,vars,meta,tasks}/main.yml`, `roles/litellm/templates/config.yaml.j2`,
  `roles/litellm/README.md` (README written by a sonnet sub-agent, reviewed by the executor).
- `bin/litellm-cutover-backup.sh`, `bin/litellm-rollback.sh`: design §6/§7 scripts plus header
  comments. Test-only env overrides `BACKUP_ROOT` and `LITELLM_COMPOSE_DIR` default to the real
  paths. shfmt reformatted the indentation only.
- `test/litellm/run-rehearsals.sh` and test doubles `test/litellm/bin/{docker,curl,direnv,cp,sha256sum,sleep,pgrep}`.

Modified:

- `roles/bootstrap/tasks/main.yml`: include tagged `[litellm, never]` with `apply: tags: [litellm]`.
- `Makefile`: `play-litellm`.
- `group_vars/all/vars.yml`:
  - 8 `vault_litellm_*` aliases with `default('')` (`ui_username` defaults to `admin`);
  - `litellm_db_volume_name: litellm_pgdata`;
  - the 11 models;
  - `litellm_settings`;
  - exposure lines commented out (loopback until §7 step 7).
- `test/smoke/Vagrantfile`: dummy `vault_litellm_*` stubs.
- `README.md`, `CLAUDE.md`, `BACKLOG.md`: Ollama entry extended.

Vault: not opened, not edited. "Placeholders" means the `| default('')` aliases. The role fails
closed until the owner fills the 8 keys (§5 procedure).

## Deviations from design.md (S1 version ab3c577d)

| Item | Design | Implementation | Reason |
|---|---|---|---|
| Image references | `name:tag@digest` | `name@digest`; the tag is kept as a variable, asserted and documented | community.docker `parse_repository_tag` splits on `@`, so `name:tag@digest` gives repo `name:tag` and the lookup fails (read in `_api/utils/utils.py:242`, `_common_api.py:419-449`). A digest ref matches the RepoDigests of the images compose already pulled, so no pull is needed on the laptop. |
| Volume preflight | `docker ps -q` (running containers) | `docker ps --all`: any container, running or stopped, other than `litellm-db` blocks | A stopped container with a restart policy comes back with Docker. This also matches the §7 step-3 invariant (no container left on the volume). Smoke case 3 must remove its initialising container first. |
| Untagged runs | role in full runs | include tagged `never` (runs only with `--tags litellm`) | Until the vault is filled and the cutover is done, the role fails closed. Without `never`, every untagged `make play` on the laptop would fail. Removing `never` after the cutover is decision S2-NEVER. |
| Image check assert | `no_log` | no `no_log` on the assert; the `docker_container_info` task keeps `no_log` | An assert result holds the expression and the message, not the facts it read. The failure message stays readable. |
| Script location | `roles/litellm/files/` or `bin/` | `bin/` (like `bin/open-webui-volume.sh`) | These scripts are owner-run, not deployed by the role. |
| Pull step | implicit (`pull: missing`) | explicit `docker_image_pull` (`not_present`) of both digests before the preflights | The `PG_VERSION` check runs `--pull never` on the DB image. |
| DB container | (not specified) | `stop_timeout: 60` | Gives Postgres time for a clean shutdown (checkpoint) on `docker stop`. |

## Verification and evidence

Evidence files are in `/tmp/claude-1000/lb-litellm-evidence/`. Ansible commands ran with the dummy vault password file (workflow §4.1).

| What | Method | Result | Status |
|---|---|---|---|
| YAML lint | `.venv/bin/yamllint .` | exit 0 | VERIFIED |
| Syntax | `.venv/bin/ansible-playbook playbook.yml --syntax-check` | exit 0 | VERIFIED |
| ansible-lint | `.venv/bin/ansible-lint` | exit 0, "0 failure(s), 0 warning(s) in 102 files", profile production (vault "Decryption failed" warning expected) | VERIFIED |
| pre-commit + gitleaks | `pre-commit run --files <24 staged files>`, and again at both commits | exit 0; Detect hardcoded secrets, detect private key, shfmt, ShellCheck, Ansible-lint, yamllint Passed | VERIFIED |
| Test doubles lint | — | `test/litellm/bin/*` have no `.sh` suffix, so the shellcheck/shfmt hooks skip them | NOT_VERIFIED (test code only) |
| Tag gating | `ansible-playbook playbook.yml --list-tasks [--tags litellm]` | tagged: include `TAGS: [litellm, never]` listed; untagged: absent (Open WebUI and Portainer still listed) | VERIFIED |
| config.yaml equivalence | template rendered in Python with Ansible's `to_nice_yaml`, `yaml.safe_load` compared with `/opt/litellm/config.yaml` | EQUAL | VERIFIED |
| `no_log` on secret tasks (§11) | parse tasks, flag every task referencing `litellm_(master\|salt\|db\|ui)_` or `litellm_provider_env` | all 3 flagged tasks carry `no_log` (secrets assert, db container, app container) | VERIFIED |
| Filter parameters (§11) | read `tasks/main.yml` | the complete set is passed (name, chain, label, owner_role, container_name, bind_address, host_port, container_port, allowed_sources, `container_info_no_log: true`) | VERIFIED |
| `docker_port_filter` templates unchanged | `git diff 4bdc83a HEAD -- roles/docker_port_filter` | empty | VERIFIED |
| Backup/rollback control flow | `test/litellm/run-rehearsals.sh` | exit 0, 29/29: backup success, 7 abort points, 4 recovery failures; rollback R1–R6, step-3 partial, identical compose files; 9 hard stops | VERIFIED (stub only) |
| Role on Docker (smoke 1–9, AC1 second run `changed=0`) | `vagrant up` with `LAPTOP_BOOTSTRAP_TAGS=docker` | refused: `Name smoke_default ... is already taken` (VM owned by the `portainer` worktree, running) | NOT_VERIFIED |
| Real-host `--check` | — | needs the vault; `--diff` is excluded (secrets) | NOT_VERIFIED (listed for the cutover) |
| Code-level `community.docker` behaviour with digest refs | source reading | consistent | VERIFIED (code); runtime NOT_VERIFIED |

## Acceptance criteria

| AC | Status | Evidence / what remains |
|---|---|---|
| AC1 role checklist | PARTIAL: static parts VERIFIED, runtime NOT_VERIFIED | Pinned digests and versions, no compose, loopback default, filter before publish, vault aliases + `no_log`, readiness + image check, `make play-litellm`: lint and code. Second run `changed=0` and smoke cases: blocked by the VM name conflict. |
| AC2 continuity after cutover | NOT_VERIFIED | Cutover not authorized in S2 (owner go). The config is equivalent, the DB is adopted as is, the salt comes from the vault. |
| AC3 LAN via Caddy | NOT_VERIFIED | S3 (homelab) and §7 step 7. |
| AC4 no secret | PARTIAL | gitleaks hook passed on all committed files; no value was read, printed or written; smoke stubs are dummy values. Logs and terminal output during the cutover are still to be checked. |
| AC5 rollback | PARTIAL | Shipped (`bin/litellm-rollback.sh`); rehearsed with test doubles (29 cases). Docker rehearsal (smoke 8) not run. Compose files untouched. |
| AC6 docs | PARTIAL | Role README, README, CLAUDE.md and BACKLOG done. Homelab Caddy ADR is S3. |

## Risks and limitations

- Docker semantics are unproven until the smoke VM runs:
  - `docker_image_pull` with a digest-only name;
  - `docker_container` with `name@digest` (code reading says it works);
  - healthcheck comparison idempotence;
  - `restart:` driven by a config change;
  - compose network recreation in the rollback.
- `PROXY_BASE_URL` behind Caddy: not set (`litellm_proxy_base_url: ""`). Whether the UI needs it at `https://litellm.internal` is checked in S3.
- The `PG_VERSION` probe runs a throwaway container even under `--check` (`check_mode: false`, `--rm`, read-only mount, no network).
- The secrets assert is `no_log`, so its failure message is hidden too. The task name says which check failed, not which key.

## Repository state

- Branch `feat/litellm-local`, HEAD `9362ec1`, 2 local commits on `4bdc83a`, not pushed, no PR.
- `git diff --stat 4bdc83a HEAD`: 24 files, 2027 insertions, 3 deletions.
- Untracked, pilot-owned: `mission.md`, `AUDIT.md`, review/correction/s2 briefs, `review-1.md`,
  `review-2.md`. `report.md` (this file) is committed after 9362ec1.
- Infrastructure: none changed. Smoke VM: none created; the `portainer` worktree's VM is untouched.

## Decisions required

- S2-VM: run the smoke cases.
  - Context: one libvirt name `smoke_default` is shared by every worktree; the `portainer` worktree's VM is running.
  - Options:
    1. The owner stops or destroys that VM (`make smoke-down` from the `portainer` worktree), then the executor runs smoke 1–9 here (recommended if that VM is no longer in use; not checked).
    2. Add a `LAPTOP_BOOTSTRAP_VM_PREFIX` override to the Vagrantfile (small repo change, separate scope).
  - Blocks: the AC1 runtime proof and the Codex S2 review of the rollback on Docker.
- S2-NEVER: remove `never` from the include after a verified cutover (recommended), or keep `make play-litellm` as the only entry point.
- Owner actions not yet due: fill the 8 vault keys (§5, private terminal), cutover go (§7), S3 homelab.

## Recommended next action

- Owner: decision S2-VM. Then the executor runs §11 smoke 1–9 (`make smoke-replay TAGS=litellm`, twice) and updates this report.
- Pilot: Codex S2 review of commit 9362ec1, including the rollback rehearsals (S1-CAP).
- Not safe without the owner: anything on the laptop (`make play-litellm`, scripts, cutover).
