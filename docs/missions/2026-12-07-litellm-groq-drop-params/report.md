# Report — mission 2026-12-07-litellm-groq-drop-params

Verdict: PASS (AC1-AC5; AC6 is the owner's, after merge)
Version: PR #76 head = the commit that adds this report (on top of content commit `aa761a9`; the exact head SHA is in the pilot signal line)
PR: https://github.com/TiPunchLabs/laptop-bootstrap/pull/76 (open, not merged)
Executor: Claude Code session `exec-groq-drop`, model Claude Opus 5.5 (`claude-opus-5-5`)

## Executive summary

The three Groq entries in `litellm_model_list` now carry `additional_drop_params: ["prompt_cache_key"]`.
On the pinned LiteLLM v1.109.1 image, a Codex-shaped `/v1/responses` request with `prompt_cache_key`
reaches Groq (a local capture server) without the parameter. The control run without the setting forwards
it. H1 is confirmed, so no image upgrade is needed. Nothing was applied to the laptop, and the running
`litellm` and `litellm-db` containers were not touched.

## Work performed

- Modified `group_vars/all/vars.yml`: the 3 Groq `litellm_params` flow mappings gain
  `additional_drop_params: ["prompt_cache_key"]` on a continuation line (column 21, required by yamllint).
- Created `docs/missions/2026-12-07-litellm-groq-drop-params/report.md`. `mission.md` (written by the
  pilot) is committed unchanged.
- Executed: template render (Python, no `ansible-playbook`), disposable test containers, pre-commit.
- Worktree only: `uv sync --frozen --python ../../.venv/bin/python` created the worktree `.venv` (gitignored).
  A first `uv sync` without `--python` picked Python 3.15 and failed to build `rpds-py`.
- Commit `aa761a9`, branch pushed, PR #76 opened.

## Acceptance criteria

| AC | Status | Evidence |
|---|---|---|
| AC1 | VERIFIED | `git diff --stat origin/main...HEAD`: `group_vars/all/vars.yml` (+6/-3, the 3 Groq lines only) and the mission folder. No other model or setting changed. |
| AC2 | VERIFIED | Render excerpt below. `yaml.safe_load` parses it. Only the 3 Groq models have the key. `litellm_settings` is unchanged (`drop_params: true, num_retries: 2, request_timeout: 600`). |
| AC3 | VERIFIED | Capture excerpt below: control run PRESENT, with the setting ABSENT, HTTP 200. |
| AC4 | VERIFIED | `pre-commit run --files group_vars/all/vars.yml docs/missions/.../mission.md` rc=0 (gitleaks, check-yaml, yamllint and ansible-lint all Passed). The same hooks passed at commit time. |
| AC5 | VERIFIED | PR #76 is open against main and not merged. Head = the commit adding this report. |
| AC6 | NOT_VERIFIED | Owner action after merge (see below). |
| AC-SAFE | VERIFIED | No vault read: ansible-lint ran with the dummy password file and logged `Decryption failed` on the vault, which is expected. No `make play*`. No real key (`dummy-not-a-key`, `sk-dummy-test`). The main checkout was not touched. Test containers were removed (`docker ps -a` shows no `ac3-*`). |

### AC2: rendered config.yaml excerpt

Rendered with `roles/litellm/templates/config.yaml.j2`, the public `group_vars/all/vars.yml`, and the
Ansible `to_nice_yaml`/`combine`/`bool` filters (script `render.py` in the evidence directory):

```yaml
- model_name: groq-gpt-oss-20b
  litellm_params:
    model: groq/openai/gpt-oss-20b
    api_key: os.environ/GROQ_API_KEY
    additional_drop_params:
    - prompt_cache_key
- model_name: groq-gpt-oss-120b
  litellm_params:
    model: groq/openai/gpt-oss-120b
    api_key: os.environ/GROQ_API_KEY
    additional_drop_params:
    - prompt_cache_key
- model_name: groq-qwen3.8-27b
  litellm_params:
    model: groq/qwen/qwen3.8-27b
    api_key: os.environ/GROQ_API_KEY
    additional_drop_params:
    - prompt_cache_key
```

### AC3: test on the pinned image

Setup:
- Image `ghcr.io/berriai/litellm@sha256:11175975a3093e05e92faee2fe2fe3412a3ae2fcaa849eb0fe25d5f0d8bcb2e9`.
  Inside the container, `importlib.metadata.version('litellm')` = `1.109.1`.
- Containers `ac3-litellm-without`, `ac3-litellm-with` and `ac3-litellm-with2` ran with `--network host`,
  `--host 127.0.0.1 --port 4101`, no DB, master key `sk-dummy-test`, and were removed after the run
  (`--rm`, then `docker stop`).
- Capture server: `127.0.0.1:4199`, which logs each POST body. One model, `groq-gpt-oss-20b` =
  `groq/openai/gpt-oss-20b`, `api_base: http://127.0.0.1:4199/openai/v1`, dummy key,
  `litellm_settings.drop_params: true` (as on the laptop).
- Request: `POST /v1/responses`, with `instructions`, `input` message, `tools: []`, `store: false`,
  `prompt_cache_key: "0199-codex-session-test"`, `stream` false and true.

Captured upstream requests (`POST /openai/v1/chat/completions`; v1.109.1 bridges Responses to Groq chat completions):

```
config   stream  upstream body keys                                   prompt_cache_key
without  false   messages, model, prompt_cache_key, stream            PRESENT=0199-codex-session-test
without  true    messages, model, prompt_cache_key, stream, stream_options  PRESENT
with     false   messages, model, stream                              ABSENT
with     true    messages, model, stream, stream_options              ABSENT
```

Client status:
- `with stream=true`: HTTP 200 (SSE `response.created` …).
- `with stream=false`: HTTP 200 on the second run. The upstream body was
  `{"model": "openai/gpt-oss-20b", "messages": [...], "stream": false}`.
- The first non-stream runs (with and without the setting) returned HTTP 400
  `'ModelResponse' object has no attribute 'service_tier'`. This came from the first mock reply, which
  lacked `service_tier`. The error happens while LiteLLM parses the response, after the upstream body has
  been captured. Adding `service_tier` to the mock fixed it. It is a mock artifact, not a gateway
  behaviour: real Groq replies carry `service_tier`.
- The control run cannot show Groq's real 400 (no real provider is called). It does show the parameter
  reaching the upstream, which is the cause of the 400 seen by the pilot's probe.

## Delegations

None. The mechanical steps (container runs, capture parsing, pre-commit) were short, so the executor
session (Claude Opus 5.5) ran them directly rather than writing subagent briefs.

## Evidence location

`~/.local/share/laptop-bootstrap-agent/2026-12-07-litellm-groq-drop-params/` contains `render.py`,
`config.rendered.yaml`, `precommit.log`, and `ac3/` (capture server, both configs, request, `captures*.jsonl`,
responses, container logs). No secret is stored there; only dummy keys are used.

## Risks and limitations

- The test proves the drop on the Responses → chat-completions bridge for Groq on v1.109.1. A future image
  bump must keep `additional_drop_params`. Re-run AC3 or the pilot probe after any bump.
- The Codex review is routed by the pilot. It is not run by this executor.

## Owner apply (AC6, after merge)

```sh
# from the main checkout, on main after merging PR #76
git switch main && git pull
make play-litellm
```

Then the pilot reruns its probe: `POST /v1/responses` on `groq-gpt-oss-20b` with `prompt_cache_key` must
return HTTP 200.
