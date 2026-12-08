#!/usr/bin/env bash
# Filtered state check of the LiteLLM gateway deployed by roles/litellm.
# Prints only HTTP status codes, booleans, counts, names of Docker objects and
# the firewall unit state: never a response body, a header, an environment or a
# key. The master key is read from the running container into a variable and
# handed to curl through a file descriptor (not on its command line).
#
#   bin/litellm-check.sh        (or: make litellm-check)
#   exit 0: gateway healthy, management API protected, pinned image, DB model
#   storage on, no provider key in the environment, Postgres not published.
#   Catalogue counts (models, keys) are informational.
#
# Needs docker access (docker group or root). The chain rule count needs root
# (sudo -n); without it the line says needs-root.
set -uo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
APP=${LITELLM_CONTAINER:-litellm}
DB=${LITELLM_DB_CONTAINER:-litellm-db}
URL=${LITELLM_URL:-http://127.0.0.1:${LITELLM_HOST_PORT:-4000}}
fails=0

out() { printf '%s=%s\n' "$1" "$2"; }
want() { # want <name> <value> <expected regex>
	out "$1" "$2"
	[[ $2 =~ ^($3)$ ]] || fails=$((fails + 1))
}

# get <path> [auth]: sets CODE and BODY. Body stays in memory, never printed.
get() {
	local resp
	if [ "${2:-}" = auth ]; then
		resp=$(curl -sS -m 10 -w '\n%{http_code}' -H @<(printf 'Authorization: Bearer %s\n' "$MK") "$URL$1" 2>/dev/null)
	else
		resp=$(curl -sS -m 10 -w '\n%{http_code}' "$URL$1" 2>/dev/null)
	fi
	CODE=${resp##*$'\n'}
	BODY=${resp%$'\n'*}
	[[ $CODE =~ ^[0-9]{3}$ ]] || CODE=000
}

# jcount <python expression on d>: prints its result, or parse_error.
jcount() {
	python3 -I -c "import json,sys
try:
    d=json.loads(sys.stdin.read()); print($1)
except Exception:
    print('parse_error')" <<<"$BODY" 2>/dev/null || echo parse_error
}

if ! docker container inspect "$APP" >/dev/null 2>&1; then
	out app_container_present false
	echo "RESULT=FAIL"
	exit 1
fi
MK=$(docker exec "$APP" printenv LITELLM_MASTER_KEY 2>/dev/null)
want master_key_present "$([ -n "$MK" ] && echo true || echo false)" true

get /health/readiness
want readiness_http "$CODE" 200
want readiness_db_connected "$(jcount "str(d.get('db')=='connected').lower()")" true

get /model/info
want model_info_noauth_http "$CODE" '401|403'
get /model/info auth
want model_info_auth_http "$CODE" 200
out model_info_count "$(jcount "len(d['data'])")"
get /v1/models auth
want v1_models_auth_http "$CODE" 200
out v1_models_count "$(jcount "len(d['data'])")"
get /key/list auth
want key_list_auth_http "$CODE" 200
out key_list_count "$(jcount "len(d['keys'])")"
unset MK BODY

want store_model_in_db "$(docker exec "$APP" grep -cx '  store_model_in_db: true' /app/config.yaml 2>/dev/null | grep -qx 1 && echo true || echo false)" true
# Names only, counted inside the container: provider keys are not injected anymore.
n=$(docker exec "$APP" sh -c 'env | cut -d= -f1 | grep -cE "_API_KEY$"; true' 2>/dev/null)
want provider_key_env_count "${n:-error}" 0

pinned="$(sed -nE 's/^litellm_image: (.+)$/\1/p' "$REPO/roles/litellm/defaults/main.yml")@$(sed -nE 's/^litellm_image_digest: (sha256:[0-9a-f]{64})$/\1/p' "$REPO/roles/litellm/defaults/main.yml")"
want image_pinned "$([ "$(docker inspect "$APP" --format '{{.Config.Image}}' 2>/dev/null)" = "$pinned" ] && echo true || echo false)" true

out db_volume "$(docker inspect "$DB" --format '{{range .Mounts}}{{if eq .Destination "/var/lib/postgresql/data"}}{{.Name}}{{end}}{{end}}' 2>/dev/null || echo error)"
want db_published_ports "$(docker port "$DB" 2>/dev/null | wc -l)" 0

out firewall_unit "$(systemctl is-active litellm-firewall.service 2>/dev/null)"
if rules=$(sudo -n iptables -S LITELLM-INGRESS 2>/dev/null); then
	out firewall_chain_rules "$(grep -c . <<<"$rules")"
else
	out firewall_chain_rules needs-root
fi

if [ "$fails" -eq 0 ]; then echo "RESULT=PASS"; else
	echo "RESULT=FAIL ($fails)"
	exit 1
fi
