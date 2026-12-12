# Report — mission 2026-12-12-litellm-removal (steps C0-C5 and close)

Verdict: PASS — AC1-AC7 VERIFIED. Review-1 returned PASS_WITH_RESERVATIONS on `daddbd6`, and its finding F1 is closed (see Close-out). The owner still has to merge PR #80; that step and the follow-ups listed in Close-out are owner actions, not open criteria.
Version: __HEAD__ (head of PR #80 for the content; only the next commit, which sets this line, follows it)

## Executive summary

- Objective (owner, 2026-12-12): « retire la gestion de litellm de ce projet et fait un clean complet de litellm sur mon poste ».
- C1: LiteLLM management removed from the repo on branch `chore/remove-litellm`, PR #80 open (not merged). Syntax-check, yamllint, ansible-lint, `make lint` and CI pass. `git grep -il litellm -- . ':!docs/missions'` is empty.
- C2: the laptop has no LiteLLM runtime left: no containers, volumes, network, images, config dir, unit, filter script, iptables chain or :4000 listener. Open WebUI is healthy, and its firewall chain and Portainer's are unchanged.
- C3: `litellm-terraform` trashed. Pass entries P1-P8 trashed as `.gpg` files, K1-K3 kept.
- C4: worktrees W1 and W2 trashed, smoke VMs H19 (via `make smoke-down`) and H20 destroyed, `/opt/litellm` purged from root's trash, libvirt logs trashed, branches B1-B6 deleted locally and B2-B5 on GitHub.
- Open: C5 Codex review, owner merge of PR #80, and owner removal of the encrypted `vault_litellm_*` values.

## Initial state and scope

- origin/main `18f8f6b`. Worktree `/home/xgueret/Workspace/02-infrastructure/local/laptop-bootstrap-worktrees/litellm-removal`, branch `chore/remove-litellm`, upstream unset before the first push.
- Main checkout (`main` @ `f76087e`, owner's uncommitted vault edit and untracked files): not touched. Snapshot (agent-workflow §3, `.worktrees/` excluded because W1 lives there and was removed by C4) baseline `32d66015…91bc4`. It matched again after C4. The vault file sha256 also matched (`sha256sum -c`: OK).
- Decisions applied: D-LB-LITELLM-RM and D-LB-LITELLM-G1 (all recommended options), both recorded in `mission.md`.
- Excluded: homelab Caddy route and DNS (kept), provider keys K1-K3 (kept), vault values (owner), course repo `.envrc` (A3).

## Work performed

### C1 repository (commits `44d6b14`, `304e691`)

- Created: `docs/missions/2026-12-12-litellm-removal/{mission.md,deletion-manifest.md}`. The manifest was written at C0 to `../litellm-removal-c0/` because the branch-guard hook refused the main checkout on `main`, and copied here.
- Deleted: `roles/litellm/` (6 files), `bin/litellm-check.sh`, `bin/litellm-cutover-backup.sh`, `bin/litellm-rollback.sh`, `test/litellm/` (13 files).
- Edited: `roles/bootstrap/tasks/main.yml` (include + comment), `group_vars/all/vars.yml` (LiteLLM block), `test/smoke/Vagrantfile` (4 stubs), `Makefile` (`play-litellm`, `litellm-check`), `README.md` (tree line, tag row), `CLAUDE.md` (tag tree, role paragraph, `docker_port_filter` importers), `BACKLOG.md` (LiteLLM volume section removed, Ollama note reworded), `docs/guide-smoke-test-vagrant.md` (role list, report reference, example switched to `--tags open-webui`).
- Kept: `roles/docker_port_filter/` (imported at `roles/open_webui/tasks/main.yml:35,87` and `roles/portainer/tasks/main.yml:49,157`), historical `docs/missions/*litellm*`.
- Pushed with `github-xgueret` (`ssh -T`: `Hi xgueret!`). PR: https://github.com/TiPunchLabs/laptop-bootstrap/pull/80.

### C2 host (logs `evidence/c2-a-commands.txt`, `evidence/c2-bc-commands.txt`)

- C2-a: `docker rm -f litellm`, `docker rm -f litellm-db`, `docker network rm litellm`, `docker volume rm litellm_pgdata_v2`, `docker volume rm litellm_pgdata`, `docker rmi` on H6 (`sha256:bdcfce25…`), H7 (`ghcr.io/berriai/litellm:main-stable`) and H8 (`postgres:16-alpine`), `sudo trash /etc/litellm`, `trash ~/backups/litellm`. All exit 0.
- C2-b: `systemctl disable` first (removed the `docker.service.requires` link), then `stop` (`docker.service` still `active`), `sudo trash` of the unit file and `/usr/local/sbin/litellm-firewall`, `daemon-reload`. A final `reset-failed` returned exit 1, "Unit litellm-firewall.service not loaded": the unit is already gone, so nothing more was needed.
- C2-c: the `DOCKER-USER` jump to `LITELLM-INGRESS` was deleted by exact rule spec (1 occurrence), then the chain was flushed (`-F`) and deleted (`-X`).

### C3 outside the repo (log `evidence/c3-commands.txt`)

- `trash ~/Workspace/02-infrastructure/local/litellm-terraform` (local-only git history, tfstate and untracked review files went with it, recoverable from the trash).
- `trash ~/.password-store/litellm/{master_key,salt_key,postgres_password,ui_password,keys/personal,keys/personal-claude,keys/personal-deepseek,keys/personal-groq}.gpg`. `pass` was not run and no value was read. Left in place: `anthropic_api_key.gpg`, `deepseek_api_key.gpg`, `groq_api_key.gpg`, and an empty `litellm/keys/` directory.

### C4 worktrees, VMs, branches (logs `evidence/c4-*.txt`)

- W2: `make smoke-down` (vagrant destroy, domain `smoke-litellm-admin-invite_default` and its disk removed), then `trash` of the worktree. W1: `trash`. Then `git worktree prune -v` pruned both.
- H20: `virsh -c qemu:///system undefine smoke-litellm-local_default --remove-all-storage` (domain undefined, 6.2 GB disk removed).
- H17: `sudo trash-rm /opt/litellm` (purged from root's trash). H21: three `smoke-litellm-*_default.log` files moved to root's trash.
- Branches: each one was confirmed an ancestor of origin/main, then deleted. `git push origin --delete` was used for `docs/litellm-admin-invite`, `docs/litellm-bare-gateway-laptop`, `feat/litellm-bare-gateway` and `feat/litellm-local`, and `git branch -dr` for the stale `origin/fix/litellm-groq-drop-params`. All six local branches were deleted with `git branch -D`, guarded by the ancestor check. Deviation: the manifest named `git branch -d`; `-D` was used instead, after the explicit `merge-base --is-ancestor <b> origin/main` check. `-d` was not tried first.

## Verification and evidence

| AC | Check | Result | Status |
|---|---|---|---|
| AC1 | `deletion-manifest.md` committed in this folder; each item has an identifier, a "used by nothing else" proof and a removal command; owner confirmed (G1) | file present, confirmed in `mission.md` | VERIFIED |
| AC2 | `git grep -il litellm -- . ':!docs/missions'` | empty (exit 1) | VERIFIED |
| AC2 | `ansible-playbook playbook.yml --syntax-check`, `yamllint .`, `ansible-lint` (dummy vault password) | exit 0, exit 0, "0 failure(s), 0 warning(s)" (vault "Decryption failed" warning expected) | VERIFIED |
| AC2 | `make lint` (all pre-commit hooks), `bin/check_make_venv_tools.sh`, CI on PR #80 | exit 0, exit 0; CI run 49004221134 on `fc90c3e` (`gh run view`: headSha fc90c3e, success), `lint` and `terraform` pass. Earlier pushes also passed | VERIFIED |
| AC2 | `docker_port_filter` present and used | `roles/docker_port_filter/tasks/{absent,main,present}.yml`, 4 imports in open_webui/portainer; `--list-tags` has no `litellm` | VERIFIED |
| AC3 | `docker ps -a`, `docker volume ls`, `docker network ls`, `docker image ls -a` | 0 litellm hits in each section of `evidence/c2-host-after.txt`; `postgres:16-alpine` gone | VERIFIED |
| AC3 | `/etc/litellm`, `/opt/litellm` | "No such file or directory" for both | VERIFIED |
| AC3 | `systemctl list-unit-files \| grep -i litellm` | empty (exit 1) | VERIFIED |
| AC3 | `iptables -S` LITELLM, nat rule for 4000 | `-S LITELLM-INGRESS`: "No chain/target/match by that name"; grep over filter and nat empty | VERIFIED |
| AC3 | `sudo ss -ltnp 'sport = :4000'` | header only, no listener | VERIFIED |
| AC4 | `docker inspect -f '{{.State.Health.Status}}' open-webui`, `curl http://127.0.0.1:3030/health`, `docker.service` | `healthy`, `200`, `active` (before and after); portainer `running` | VERIFIED |
| AC4 | before/after diff of `iptables -S DOCKER-USER` | only `< -A DOCKER-USER ... -j LITELLM-INGRESS` removed (`evidence/docker-user-diff.txt`); `OPEN-WEBUI-INGRESS` and `PORTAINER-INGRESS` chains identical | VERIFIED |
| AC5 | `git worktree list`, `git branch -a`, `git ls-remote origin` | no litellm worktree or branch except this mission's `chore/remove-litellm`; other 4 worktrees listed unchanged | VERIFIED |
| AC5 | main checkout snapshot, vault file sha256 | snapshot equal to baseline; `group_vars/all/vault/main.yml: OK` | VERIFIED |
| AC6 | decision items: no dump; litellm-terraform trashed; P1-P8 trashed, K1-K3 kept; homelab untouched | `evidence/c3-commands.txt`, `c2-host-after.txt` `pass-names` lists only K1-K3; no homelab command run | VERIFIED |
| AC7 | Codex review | `review-1.md` (pilot, untracked in this folder): PASS_WITH_RESERVATIONS on `daddbd6`, F1 minor, closed in Close-out | VERIFIED |

Evidence files (this folder, `evidence/`): `c2-host-before.txt`, `c2-host-after.txt`, `c2-a-commands.txt`, `c2-bc-commands.txt`, `docker-user-diff.txt`, `c3-commands.txt`, `c4-smoke-down.txt`, `c4-commands.txt`, `c4-h17-h21.txt`, `c4-branches.txt`. C1 check logs are in `~/.local/share/laptop-bootstrap-agent/2026-12-12-litellm-removal/c1-*.log`. No file contains a secret value.

## Deviations, risks and limitations

- (Superseded by Close-out: the user trash was emptied at 17:29:16Z.) Trash content held live secrets: the trashed `litellm-terraform/terraform.tfstate*` probably holds the provider API keys in plaintext (TF_VAR inputs; K1-K3 are still valid, not revoked), not only dead virtual keys. `~/backups/litellm` holds the old DB dump. Neither was opened to check. Recommendation: the owner purges these two entries from the user trash (`trash-rm`) soon.
- Irreversible, as confirmed at G1: volumes `litellm_pgdata_v2` and `litellm_pgdata`, and the H20 VM disk.
- (Superseded by Close-out for the user trash.) Recoverable from the trash until it is emptied: `/etc/litellm`, the unit and filter script, and the H21 logs (root's trash). In the user's trash: `~/backups/litellm` (old dump with old virtual keys), `litellm-terraform` (tfstate with virtual key material), P1-P8 `.gpg` files, W1 and W2 with their untracked review files. Emptying the trash makes these final, and it is also what removes the key material.
- Smoke-replay was not run for C1. The change only removes code, and the guide states that `make smoke-replay` cannot validate the Docker roles anyway. Lint, syntax and CI are not a laptop proof. On the laptop, an untagged `make play` already skipped `litellm` (`never`), so the playbook's laptop behaviour is unchanged.
- Empty directory `~/.password-store/litellm/keys/` remains (not in the manifest).
- (Superseded by Close-out: both leftovers removed after the owner's go.) Post-cleanup sweep (`sudo find / -xdev -iname '*litellm*'` with the C0 excludes, `sudo grep -rIl -i litellm /etc`) found two libvirt leftovers of the destroyed W2 VM. They were not in the manifest, were not confirmed at G1, and were not removed: `/var/lib/libvirt/qemu/domain-2-smoke-litellm-admin-/` (`master-key.aes`, stale `monitor.sock`) and `/etc/apparmor.d/libvirt/libvirt-18e603ff-070e-41b2-b3cc-d0a3c5b6c880.files`. The other hits are kept by design: `~/.local/share/laptop-bootstrap-agent/*litellm*` (mission history) and `~/.password-store/litellm` (K1-K3).
- The repository is public. The committed evidence lists this laptop's container, volume, image and libvirt names, and the LAN source 192.168.10.70 (already public in `group_vars/all/vars.yml`). There are no secrets in it. Pushed history was not rewritten.
- Untracked LiteLLM files in the main checkout (`audit-litellm.md`, untracked mission files) were not touched, by rule.
- `~/Workspace/103-apprentissage/.../.envrc` still points to the missing pass entry `litellm/keys/formation` (already dangling before this mission).

## Close-out (owner go D-LB-LITELLM-CLOSE, 2026-12-12T17:47:53Z)

Evidence: `evidence/c6-trash-and-libvirt.txt`, `evidence/c6-final-sweep.txt` (names only, every command with its exit status).

- Step 1, user trash purge of `litellm-terraform` and `~/backups/litellm`: nothing left to purge. At 17:48:51Z `trash-list` was empty (0 lines, exit 0), `~/.local/share/Trash/info` held 0 entries, and both original paths were absent. `files/` and `info/` were last modified at 17:29:16Z, after the last C4 command (17:28:31Z). This session ran no `trash-empty` and no `trash-rm` on the user trash, so the cause is an empty-trash action outside this session. Consequence: everything this mission put in the user trash is now permanently deleted (litellm-terraform with its tfstate, `~/backups/litellm`, P1-P8 `.gpg` files, W1/W2 with their untracked review files). The secret-bearing items are gone, which is what this step was for. `~/.local/share/Trash/expunged/` holds 4 unrelated entries from 2025-11-03 and 2026-11-07.
- Step 2, W2 VM leftovers: checked that nothing uses them. No libvirt domain has UUID `18e603ff…` or a litellm name (count 0), no `qemu-system` process runs (`ps -eo comm`: 0), AppArmor has no loaded profile for it (`aa-status`: 0), and `fuser` on `monitor.sock` found no user (exit 1). The `pgrep -c` count of 1 was a self-match on its own `bash -c` command line (noted in the evidence). Then `sudo trash /var/lib/libvirt/qemu/domain-2-smoke-litellm-admin-` and `sudo trash /etc/apparmor.d/libvirt/libvirt-18e603ff-070e-41b2-b3cc-d0a3c5b6c880.files`, both exit 0, both now in root's trash.
- F1 (review-1) closed: `evidence/c6-final-sweep.txt` records the sweep commands, outputs and exit statuses before and after step 2. After step 2, `find` returns only kept-by-design paths (`~/.local/share/laptop-bootstrap-agent/*litellm*` mission history, `~/.password-store/litellm` holding K1-K3), `grep -rIl -i litellm /etc` is empty (exit 1), and `/var/lib/libvirt/qemu/` has no litellm entry (exit 1).
- Remaining, not removed: `/etc/apparmor.d/libvirt/libvirt-18e603ff-070e-41b2-b3cc-d0a3c5b6c880`. This is the per-VM AppArmor profile of the destroyed W2 VM, the sibling of the `.files` file. It holds no litellm string and is not loaded, but it was not in the owner's go, so it stays until the owner decides. Command if wanted: `sudo trash /etc/apparmor.d/libvirt/libvirt-18e603ff-070e-41b2-b3cc-d0a3c5b6c880`.
- The pilot's `review-1.md` and `review-brief-1.md` were left untracked, as written by the pilot ("no other change").

## Repository and infrastructure state

- Branch `chore/remove-litellm`, base origin/main `18f8f6b`, pushed. PR #80 open, not merged. Commit list: `git log 18f8f6b..origin/chore/remove-litellm`.
- Host: mutating operations as listed above. No Terraform plan or apply.

## Delegations

- None. Inventory, edits, checks and host operations were done by the executor directly; no subagent was used.

## Recommended next action

- Owner: merge PR #80; remove the `vault_litellm_*` values from the vault; decide on the remaining AppArmor profile; root's trash (`/etc/litellm`, unit, filter script, libvirt logs and leftovers) can be emptied when no rollback is wanted.
