#!/usr/bin/env bash
# Tracing off before anything else: an inherited xtrace (bash -x, exported
# SHELLOPTS) would print the master key assignment and the auth header.
set +xv
unset BASH_XTRACEFD
set -uo pipefail
# Filtered state check of the LiteLLM gateway deployed by roles/litellm.
# Prints only HTTP status codes, booleans, counts, names of Docker objects and
# the firewall unit state: never a response body, a header, an environment or a
# key. The master key is read from the running container into a variable and
# handed to curl through a file descriptor (not on its command line).
#
#   bin/litellm-check.sh              (or: make litellm-check)
#   bin/litellm-check.sh --rollback   old configuration (role README → Rollback):
#                                     store_model_in_db false, provider keys present
#
# Exit 0, RESULT=PASS: every observation was made and holds (catalogue counts
# must be measured; their value is informational). Exit 1, RESULT=FAIL: an
# observation failed or does not hold. Exit 2, RESULT=INCOMPLETE: everything
# observed holds, but the LAN filter chain could not be read (needs root).
#
# Needs docker access (docker group or root).

REPO=$(cd "$(dirname "$0")/.." && pwd)
APP=${LITELLM_CONTAINER:-litellm}
DB=${LITELLM_DB_CONTAINER:-litellm-db}
URL=${LITELLM_URL:-http://127.0.0.1:${LITELLM_HOST_PORT:-4000}}
PROFILE=current
case "${1:-}" in
--rollback) PROFILE=rollback ;;
"") ;;
*)
	echo "usage: $0 [--rollback]" >&2
	exit 64
	;;
esac
fails=0 unobserved=0
# Assigned through cmd (printf -v).
app_state='' MK='' n='' img='' vol='' ports='' binds=''

out() { printf '%s=%s\n' "$1" "$2"; }
want() { # want <name> <value> <expected regex>
	out "$1" "$2"
	[[ $2 =~ ^($3)$ ]] || fails=$((fails + 1))
}

# get <path> [auth]: sets CODE and BODY. Body stays in memory, never printed.
# A failed transfer (curl exit status != 0) gives CODE=000 and an empty body,
# whatever curl wrote before failing.
get() {
	local resp rc
	if [ "${2:-}" = auth ]; then
		resp=$(curl -sS -m 10 -w '\n%{http_code}' -H @<(printf 'Authorization: Bearer %s\n' "$MK") "$URL$1" 2>/dev/null)
	else
		resp=$(curl -sS -m 10 -w '\n%{http_code}' "$URL$1" 2>/dev/null)
	fi
	rc=$?
	CODE=${resp##*$'\n'}
	BODY=${resp%$'\n'*}
	if [ "$rc" -ne 0 ] || ! [[ $CODE =~ ^[0-9]{3}$ ]]; then
		CODE=000
		BODY=
	fi
}

# jval <python expression on d>: prints its result, or parse_error. The body must
# be a JSON object; n(x) is the length of x when x is a list, an error otherwise
# (a string, object or null is a schema error, never a count of 0).
jval() {
	python3 -I -c "import json,sys
def n(x):
    if not isinstance(x, list): raise TypeError
    return len(x)
try:
    d=json.loads(sys.stdin.read())
    if not isinstance(d, dict): raise TypeError
    print($1)
except Exception:
    print('parse_error')" <<<"$BODY" 2>/dev/null || echo parse_error
}

# cmd <var> <command...>: stdout into <var>, or the literal "error" when the
# command fails (exit status kept, not hidden by a pipe).
cmd() {
	local __v
	if __v=$("${@:2}" 2>/dev/null); then printf -v "$1" '%s' "$__v"; else printf -v "$1" error; fi
}

cmd app_state docker container inspect "$APP" --format '{{.State.Running}}'
if [ "$app_state" != true ]; then
	out app_running false
	echo "RESULT=FAIL (1)"
	exit 1
fi
cmd MK docker exec "$APP" printenv LITELLM_MASTER_KEY
[ "$MK" = error ] && MK=
want master_key_present "$([ -n "$MK" ] && echo true || echo false)" true

get /health/readiness
want readiness_http "$CODE" 200
want readiness_db_connected "$(jval "str(d['db']=='connected').lower()")" true

get /model/info
want model_info_noauth_http "$CODE" '401|403'
get /model/info auth
want model_info_auth_http "$CODE" 200
want model_info_count "$(jval "n(d['data'])")" '[0-9]+'
get /v1/models auth
want v1_models_auth_http "$CODE" 200
want v1_models_count "$(jval "n(d['data'])")" '[0-9]+'
get /key/list auth
want key_list_auth_http "$CODE" 200
want key_list_count "$(jval "n(d['keys'])")" '[0-9]+'
get /user/list auth
want user_list_auth_http "$CODE" 200
want user_list_count "$(jval "n(d['users'])")" '[0-9]+'
MK=
unset MK BODY

if [ "$PROFILE" = rollback ]; then store=false provider='[1-9][0-9]*'; else store=true provider=0; fi
# In-container grep: $? 0 or 1 (match or not) is a measurement, 2 (unreadable) an error.
# shellcheck disable=SC2016
cmd n docker exec "$APP" sh -c 'grep -cx "  store_model_in_db: true" /app/config.yaml; [ $? -le 1 ]'
case $n in 1) v=true ;; 0) v=false ;; *) v=error ;; esac
want store_model_in_db "$v" "$store"
# Names only, counted inside the container.
# shellcheck disable=SC2016
cmd n docker exec "$APP" sh -c 'env | cut -d= -f1 | grep -cE "_API_KEY$"; [ $? -le 1 ]'
want provider_key_env_count "$n" "$provider"

pinned="$(sed -nE 's/^litellm_image: (.+)$/\1/p' "$REPO/roles/litellm/defaults/main.yml")@$(sed -nE 's/^litellm_image_digest: (sha256:[0-9a-f]{64})$/\1/p' "$REPO/roles/litellm/defaults/main.yml")"
cmd img docker inspect "$APP" --format '{{.Config.Image}}'
want image_pinned "$([ "$img" != error ] && [ "$img" = "$pinned" ] && echo true || echo false)" true

cmd vol docker inspect "$DB" --format '{{range .Mounts}}{{if eq .Destination "/var/lib/postgresql/data"}}{{.Name}}{{end}}{{end}}'
out db_volume "${vol:-missing}"
# Not through want: the sentinels "missing" and "error" would match a name regex.
[ -n "$vol" ] && [ "$vol" != error ] || fails=$((fails + 1))
# shellcheck disable=SC2016 # Go template variables, not shell
cmd ports docker inspect "$DB" --format '{{range $p, $b := .NetworkSettings.Ports}}{{if $b}}{{$p}} {{end}}{{end}}'
[ "$ports" = error ] || ports=$(wc -w <<<"$ports")
want db_published_ports "$ports" 0

# Filter expected when the app port is published off loopback. Addresses never printed.
# shellcheck disable=SC2016 # Go template variables, not shell
cmd binds docker inspect "$APP" --format '{{range $p, $b := .NetworkSettings.Ports}}{{range $b}}{{.HostIp}} {{end}}{{end}}'
if [ "$binds" = error ] || [ -z "$binds" ]; then
	want app_lan_exposed error 'true|false'
else
	lan=false
	for b in $binds; do [[ $b == 127.* ]] || lan=true; done
	out app_lan_exposed "$lan"
	if [ "$lan" = true ]; then
		want firewall_unit "$(systemctl is-active litellm-firewall.service 2>/dev/null)" active
		if rules=$(sudo -n iptables -S LITELLM-INGRESS 2>/dev/null); then
			want firewall_chain_rules "$(grep -c . <<<"$rules")" '[1-9][0-9]*'
		else
			out firewall_chain_rules unavailable-needs-root
			unobserved=$((unobserved + 1))
		fi
	fi
fi

if [ "$fails" -gt 0 ]; then
	echo "RESULT=FAIL ($fails)"
	exit 1
elif [ "$unobserved" -gt 0 ]; then
	echo "RESULT=INCOMPLETE ($unobserved not observed)"
	exit 2
fi
echo "RESULT=PASS"
