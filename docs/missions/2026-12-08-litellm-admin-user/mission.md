# Mission: restore the owner's LiteLLM admin account (invitation)

Owner, 2026-12-08T17:59:25Z, verbatim: « le projet n'a pas remis mon mdp et mon email comme user admin comme avant dans litellm », then choice « Invitation (Recommandé) » and « ok pour le choix 1 mais il faut le documenter quelque part ».

## Context

- The 2026-12-08 rebuild (mission 2026-12-08-litellm-bare-gateway, PR #77/#78) started LiteLLM v1.112.3 on a blank Postgres volume (litellm_pgdata_v2): 0 users. The owner's proxy_admin account lived in the old database (volume litellm_pgdata, kept detached, not to be touched).
- litellm_disable_env_credential_login is true: nobody can sign in to the UI. API unaffected.
- roles/litellm/README.md "Admin UI login" already notes the gap (no proxy_admin on the blank database) but gives no tested procedure for this case.

## Expected result

1. The owner's user exists in the running LiteLLM with role proxy_admin, user_email = the owner e-mail given by the pilot in the hand-off message (never write it into versioned files or evidence; use a placeholder), and an invitation link the owner opens to set their own password. The pilot relays the link; the owner signs in.
2. Documentation: a tested, step-by-step procedure "restore the admin on a blank database (invitation)" in roles/litellm/README.md (Admin UI login section), commands without printing secrets, plus the role check (proxy_admin vs internal_user_viewer, as seen 2026-11-30). On a branch from origin/main (never on main), PR, no merge.

## Authorized

- Read the master key from the running container or /etc/litellm only inside a command that never prints it (same pattern as bin/litellm-check.sh, sudo -n); call the local LiteLLM API (127.0.0.1:4000) to create the user and the invitation, and to check the role (/user/info). This is the owner-approved mutation of the running service for this mission.
- Check the exact v1.112.3 API (user/new, invitation/new, invitation link format) from docs (context7 first) or the container's code before calling it.

## Limits

- No make play / ansible-playbook on the laptop, no vault access (pass, vault-view, ansible-vault), no change to litellm_disable_env_credential_login, no touching litellm_pgdata (old volume), no models or keys created.
- Never print the master key or the invitation token in logs/evidence files committed to git; the invitation link goes only to the pilot via hc send.
- Project CLAUDE.md hard rules apply. Model economy: mechanical checks to cheaper subagents, listed.

## Acceptance criteria

| AC | Criterion | Verification |
|---|---|---|
| AC1 | Owner user exists, role proxy_admin, owner e-mail | /user/info (role, email masked in evidence) |
| AC2 | Invitation link produced and relayed to pilot; owner signs in and sees admin pages | owner confirmation |
| AC3 | README procedure tested (it is the one just used), no secret printed | PR diff |
| AC4 | Nothing else changed (users count 1, models 0, keys as before, env login still disabled) | sudo -n bin/litellm-check.sh output, filtered |

Report: report.md in this folder (written in the worktree branch, since main is guarded) with Verdict/Version. Signals to the pilot (hc send t2): 'INVITE READY litellm-admin-user <link>' as soon as the link exists, then 'REPORT READY laptop-bootstrap/2026-12-08-litellm-admin-user <verdict> <sha>'.
