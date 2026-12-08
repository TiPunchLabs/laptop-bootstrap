#!/usr/bin/env bash
# Tests of bin/litellm-check.sh with test doubles for docker, curl, systemctl and
# sudo (test/litellm/check-bin). A synthetic key stands in for the master key: no
# real key, container or network is used.
#
#   test/litellm/run-check-tests.sh   -> one line per case, exit 1 if any case fails
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
CHECK=$REPO/bin/litellm-check.sh
# Built at run time: a synthetic value, not a credential (and no key-shaped literal).
SYNTH_KEY="sk-$(printf '%s' SYNTHETIC TESTKEY)-$$"
export SYNTH_KEY
D=$REPO/roles/litellm/defaults/main.yml
PINNED="$(sed -nE 's/^litellm_image: (.+)$/\1/p' "$D")@$(sed -nE 's/^litellm_image_digest: (sha256:[0-9a-f]{64})$/\1/p' "$D")"
export PINNED
export PATH="$HERE/check-bin:$PATH"
XT=$(mktemp)
trap 'command -v trash >/dev/null && trash "$XT"' EXIT
fails=0 n=0

# leak <text>: true when the key, or its distinctive part, appears.
leak() { grep -qE 'SYNTHETICTESTKEY|Bearer sk-' <<<"$1"; }

# run <case> <args> <expected rc> <expected output regex>
run() {
	local c=$1 args=$2 want_rc=$3 want_out=$4 o rc
	n=$((n + 1))
	# shellcheck disable=SC2086
	o=$(CASE=$c bash "$CHECK" $args 2>&1)
	rc=$?
	if [ "$rc" = "$want_rc" ] && grep -Eq "$want_out" <<<"$o" && ! leak "$o"; then
		printf 'PASS %-34s rc=%s\n' "${c:-healthy}${args:+ $args}" "$rc"
	else
		fails=$((fails + 1))
		printf 'FAIL %-34s rc=%s (want %s)\n' "${c:-healthy}${args:+ $args}" "$rc" "$want_rc"
		if leak "$o"; then
			echo "     | output contains the synthetic key"
		else
			while IFS= read -r l; do echo "     | $l"; done < <(tail -n 4 <<<"$o")
		fi
	fi
}

# trace <name> <command>: the check under tracing; stdout+stderr must hold no key.
trace() {
	local o rc
	n=$((n + 1))
	o=$(bash -c "$2" 2>&1)
	rc=$?
	if [ "$rc" = 0 ] && grep -q 'RESULT=PASS' <<<"$o" && ! leak "$o"; then
		printf 'PASS %-34s rc=%s\n' "$1" "$rc"
	else
		fails=$((fails + 1))
		printf 'FAIL %-34s rc=%s%s\n' "$1" "$rc" "$(leak "$o" && echo ' key leaked')"
	fi
}

run "" "" 0 '^RESULT=PASS$'
run no_root "" 2 '^firewall_chain_rules=unavailable-needs-root$.*|^RESULT=INCOMPLETE'
run loopback,no_root "" 0 '^RESULT=PASS$'
run app_down "" 1 '^app_running=false$'
run ready_bad_json "" 1 '^readiness_db_connected=parse_error$'
run noauth_open "" 1 '^model_info_noauth_http=200$'
run model_bad_json "" 1 '^model_info_count=parse_error$'
run model_no_data "" 1 '^model_info_count=parse_error$'
run keys_missing "" 1 '^key_list_count=parse_error$'
run store_off "" 1 '^store_model_in_db=false$'
run exec_fail "" 1 '^store_model_in_db=error$'
run env_fail "" 1 '^provider_key_env_count=error$'
run providers "" 1 '^provider_key_env_count=3$'
run wrong_image "" 1 '^image_pinned=false$'
run no_mount "" 1 '^db_volume=missing$'
run db_inspect_fail "" 1 '^db_volume=error$'
run db_published "" 1 '^db_published_ports=1$'
run db_ports_fail "" 1 '^db_published_ports=error$'
run binds_fail "" 1 '^app_lan_exposed=error$'
run fw_inactive "" 1 '^firewall_unit=inactive$'
run store_off,providers --rollback 0 '^RESULT=PASS$'
# Transfer failures: valid body and status, curl exit 28 -> never accepted.
run xfer:/health/readiness "" 1 '^readiness_http=000$'
run xfer:/model/info "" 1 '^model_info_noauth_http=000$'
run xfer:/v1/models "" 1 '^v1_models_auth_http=000$'
run xfer:/key/list "" 1 '^key_list_auth_http=000$'
run xfer:/user/list "" 1 '^user_list_auth_http=000$'
# Wrong JSON types: a schema error, never a count of 0.
for r in model_info:/model/info v1_models:/v1/models key_list:/key/list user_list:/user/list; do
	for k in str obj null num; do
		run "type:${r#*:}:$k" "" 1 "^${r%%:*}_count=parse_error$"
	done
done
run type:/health/readiness:list "" 1 '^readiness_db_connected=parse_error$'
run type:/health/readiness:null "" 1 '^readiness_db_connected=false$'
run "" --rollback 1 '^store_model_in_db=true$'

# Control: the same key read, traced without the script's guard, does leak, so
# the trace cases below can detect a leak.
n=$((n + 1))
if leak "$(bash -xc 'k=$(docker exec litellm printenv LITELLM_MASTER_KEY)' 2>&1)"; then
	printf 'PASS %-34s (unguarded trace shows the key)\n' control-trace-detects
else
	fails=$((fails + 1))
	printf 'FAIL %-34s\n' control-trace-detects
fi
trace "bash -x" "bash -x '$CHECK'"
trace "exported SHELLOPTS xtrace" "set -o xtrace; export SHELLOPTS; bash '$CHECK'"
trace "BASH_XTRACEFD to a file" "exec 7>'$XT'; BASH_XTRACEFD=7 bash -x '$CHECK'; r=\$?; cat '$XT'; exit \$r"

echo "$((n - fails))/$n passed"
[ "$fails" -eq 0 ]
