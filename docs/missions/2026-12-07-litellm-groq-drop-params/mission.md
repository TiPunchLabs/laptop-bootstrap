# Mission 2026-12-07-litellm-groq-drop-params — LiteLLM: drop prompt_cache_key for Groq models

Pilot: pilotage (agent-workflow). Executor: separate Claude Code session. Reviewer: Codex (routed by the pilot).

## Objective

Owner, 2026-12-07 (verbatim): « lance une petite mission laptop-bootstrap pour le faire car c'est ce projet qui gère litellm ».
"le faire" = make the local LiteLLM gateway accept Codex requests on the Groq models.

Observed problem (pilot gateway probe, 2026-12-07 ~15:10Z, LiteLLM v1.109.1 on the laptop):
`POST /v1/responses` with `model=groq-gpt-oss-20b` and `prompt_cache_key` returns HTTP 400
`GroqException ... property 'prompt_cache_key' is unsupported`. Codex always sends this parameter. The same probe
on `claude-haiku` via `/v1/messages` returns HTTP 200. `litellm_settings.drop_params: true` is already set in
`group_vars/all/vars.yml:78-79` but does not drop this parameter on this path.

Consumer: agent-workflow mission `2026-12-06-amw-showcase-v2` (decision D-V2-GATEWAY), Codex CLI on `groq-gpt-oss-20b`.

## Expected result

The Groq entries of `litellm_model_list` in `group_vars/all/vars.yml` (groq-gpt-oss-20b, groq-gpt-oss-120b,
groq-qwen3.8-27b) drop `prompt_cache_key` before the provider call. Smallest change:
`additional_drop_params: ["prompt_cache_key"]` per model in `litellm_params` (LiteLLM docs, "Specify params to
drop", proxy config). Nothing else in the role changes.

## Acceptance criteria

| AC | Criterion | Verification |
|---|---|---|
| AC1 | The three Groq entries carry `additional_drop_params: ["prompt_cache_key"]`; no other model or setting changes | `git diff origin/main` limited to those lines and the mission files |
| AC2 | The rendered `config.yaml` contains the parameter for the three Groq models and stays valid YAML | render `roles/litellm/templates/config.yaml.j2` with the repo vars (no vault value needed), show the excerpt |
| AC3 | On LiteLLM v1.109.1 (the pinned image digest), the Responses path actually drops the parameter | Disposable container of the pinned image, isolated from the real stack (own name, own 127.0.0.1 port, no DB, dummy key), one groq model whose `api_base` points to a local capture HTTP server; send a Codex-shaped `/v1/responses` request with `prompt_cache_key`; show that the captured upstream body has no `prompt_cache_key`. Control run without the setting shows it present. If no control is possible, cite the v1.109.1 source instead. |
| AC4 | Repo checks pass | `pre-commit run --files <changed files>` (gitleaks included) |
| AC5 | Branch pushed, PR opened against main, not merged | PR URL and head SHA in report.md |
| AC6 (owner, after merge) | The live gateway accepts Codex requests on groq-gpt-oss-20b | owner runs `make play-litellm`; then the pilot reruns its probe: `/v1/responses` with `prompt_cache_key` on groq-gpt-oss-20b returns HTTP 200 |

## Assumptions

- H1: per-model `additional_drop_params` works on `/v1/responses` for Groq in v1.109.1. AC3 proves or refutes it.
  If refuted: stop and report what the test or source shows plus the smallest alternative setting. No image
  upgrade without an owner decision.
- H2: applying the change to the laptop needs the vault password, so the owner runs `make play-litellm`
  (workflow_doc: the user applies to the laptop).

## Limits and authorizations

Authorized for the executor:
- Work only in this worktree: `.worktrees/litellm-groq-drop-params`, branch `fix/litellm-groq-drop-params`
  (created by the pilot from origin/main 0a04343).
- Edit `group_vars/all/vars.yml` (Groq entries only) and the mission files.
- Disposable test containers and a local capture server for AC3, removed afterwards. Never touch containers
  `litellm` and `litellm-db`, their volumes, network or ports.
- Commit, push the branch, open the PR (`gh`; remote `github-xgueret`).

Not authorized:
- `make play*` or any change to the real laptop or the running LiteLLM stack.
- Reading or decrypting the vault; any real provider key in tests (dummy key only).
- Touching the main checkout: it holds a local owner change (`M group_vars/all/vault/main.yml`) and untracked
  files. Leave them as they are.
- Merging.

Iteration cap: 1 Codex review, then at most 1 correction cycle. Cost: no paid API call (AC3 uses a local
capture server).

Model economy: the executor may delegate mechanical work (container runs, capture parsing, pre-commit) to a
cheaper subagent (Sonnet/Haiku). report.md lists each delegation and the executor session's own model.

## Deliverable

`report.md` in this folder, committed on the branch, with: `Verdict:` (PASS / PARTIAL / BLOCKED / FAIL),
`Version:` = PR head SHA, AC table with evidence, the AC3 capture excerpt, and the owner apply command for AC6.
When done (or blocked), signal the pilot: `hc send t2 "REPORT READY laptop-bootstrap/2026-12-07-litellm-groq-drop-params <sha>"`
(or `BLOCKED <reason>`).
