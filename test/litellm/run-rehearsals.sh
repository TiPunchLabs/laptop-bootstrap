#!/usr/bin/env bash
# Control-flow rehearsals of bin/litellm-cutover-backup.sh and bin/litellm-rollback.sh
# (design §6, §7, §11). Docker, curl, direnv, cp, sha256sum, sleep and pgrep are test
# doubles from test/litellm/bin; state lives in a temp dir. Never touches Docker,
# /opt/litellm or ~/backups. Proves the scripts' decisions, not Docker semantics (the
# smoke VM does that).
#
#   test/litellm/run-rehearsals.sh   -> one line per case, exit 1 if any case fails
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
WORK=$(mktemp -d)
# Leaves no data behind: the temp dir goes to the trash when trash-cli exists.
trap 'command -v trash >/dev/null && trash "$WORK"' EXIT
fails=0 n=0

# run <script> <scenario> <FAIL list> <expected rc> <expected output regex> <expected state regex>
run() {
	local script=$1 scenario=$2 fail=$3 want_rc=$4 want_out=$5 want_state=$6 st rc state
	n=$((n + 1))
	st="$WORK/case$n"
	mkdir -p "$st/c" "$st/v" "$st/opt"
	setup "$st" "$scenario"
	ST=$st FAIL=$fail BACKUP_ROOT=$st/bk LITELLM_COMPOSE_DIR=$st/opt PATH="$HERE/bin:$PATH" \
		bash "$REPO/bin/$script" >"$st/out" 2>&1
	rc=$?
	state=$(cd "$st/c" && for c in *; do [ -e "$c" ] && printf '%s=%s ' "$c" "$(cat "$c")"; done)
	state+="files=$(cd "$st/opt" && for f in *; do [ -e "$f" ] && printf '%s,' "$f"; done)"
	# No case may leave an anonymous volume behind (restore-check helper, review-3).
	if [ -d "$st/anon" ]; then state+=" anon=$(cd "$st/anon" && for f in *; do [ -e "$f" ] && printf '%s,' "$f"; done)"; fi
	if [ "$rc" = "$want_rc" ] && grep -Eq "$want_out" "$st/out" && [[ $state =~ $want_state ]] && [[ $state != *anon=?* ]] &&
		[ "$(grep -cE '^(ABORT|ROLLBACK_FAILED)' "$st/out")" -le 1 ]; then
		printf 'PASS %-14s %-18s FAIL=%-26s rc=%s\n' "${script%.sh}" "$scenario" "${fail:--}" "$rc"
	else
		fails=$((fails + 1))
		printf 'FAIL %-14s %-18s FAIL=%-26s rc=%s (want %s) state=%s\n' "${script%.sh}" "$scenario" "${fail:--}" "$rc" "$want_rc" "$state"
		sed 's/^/     | /' "$st/out" | tail -n 5
	fi
}

# setup <state dir> <scenario>: containers as files c/<name> (running|exited), v/<name> = on the volume
setup() {
	local st=$1
	c() {
		echo "$2" >"$st/c/$1"
		if [ "${3:-}" = vol ]; then touch "$st/v/$1"; fi
	}
	case $2 in
	compose-running) c litellm-litellm-1 running && c litellm-db-1 running vol && echo y >"$st/opt/docker-compose.yml" ;;
	after-rename) c litellm-litellm-1 exited && c litellm-db-1 exited vol && echo y >"$st/opt/docker-compose.yml.disabled" ;;
	before-rename) c litellm-litellm-1 exited && c litellm-db-1 exited vol && echo y >"$st/opt/docker-compose.yml" ;;
	step3-partial) c litellm-db-1 exited vol && echo y >"$st/opt/docker-compose.yml.disabled" ;;
	after-old-removal) echo y >"$st/opt/docker-compose.yml.disabled" ;;
	after-managed-db) c litellm-db running vol && echo y >"$st/opt/docker-compose.yml.disabled" ;;
	both-managed) c litellm-db running vol && c litellm running && echo y >"$st/opt/docker-compose.yml.disabled" ;;
	recovered) c litellm-litellm-1 running && c litellm-db-1 running vol && echo y >"$st/opt/docker-compose.yml" ;;
	intruder) c rogue-pg running vol && echo y >"$st/opt/docker-compose.yml.disabled" ;;
	both-files-same) echo y >"$st/opt/docker-compose.yml" && echo y >"$st/opt/docker-compose.yml.disabled" ;;
	both-files-differ) echo y >"$st/opt/docker-compose.yml" && echo z >"$st/opt/docker-compose.yml.disabled" ;;
	no-compose) : ;;
	esac
}

OLD_UP='litellm-db-1=running litellm-litellm-1=running files=docker-compose.yml,$'
OLD_DOWN='litellm-db-1=exited litellm-litellm-1=exited'
VERIFIED='ABORT: backup failed; original stack VERIFIED running'
RECOVERY_FAILED='automatic recovery FAILED.*'

# Backup gate (§6)
run litellm-cutover-backup.sh compose-running "" 0 '^BACKUP_OK ' "$OLD_DOWN"
run litellm-cutover-backup.sh compose-running dump 1 "$VERIFIED" "$OLD_UP"
run litellm-cutover-backup.sh compose-running restore 1 "$VERIFIED" "$OLD_UP"
run litellm-cutover-backup.sh compose-running ready:litellm-restore-check 1 "$VERIFIED" "$OLD_UP"
run litellm-cutover-backup.sh compose-running stop:litellm-db-1 1 "$VERIFIED" "$OLD_UP"
run litellm-cutover-backup.sh compose-running archive 1 "$VERIFIED" "$OLD_UP"
run litellm-cutover-backup.sh compose-running cp 1 "$VERIFIED" "$OLD_UP"
run litellm-cutover-backup.sh compose-running sha 1 "$VERIFIED" "$OLD_UP"
run litellm-cutover-backup.sh compose-running dump,start:litellm-db-1 1 "${RECOVERY_FAILED}db_ready=no, app_ready=no" 'litellm-litellm-1=exited'
run litellm-cutover-backup.sh compose-running dump,ready:litellm-db-1 1 "${RECOVERY_FAILED}db_ready=no, app_ready=no" 'litellm-litellm-1=exited'
run litellm-cutover-backup.sh compose-running dump,start:litellm-litellm-1 1 "${RECOVERY_FAILED}db_ready=yes, app_ready=no" ''
run litellm-cutover-backup.sh compose-running sha,curl 1 "${RECOVERY_FAILED}db_ready=yes, app_ready=no" ''

# Rollback (§7), R1-R6 and partial states
run litellm-rollback.sh before-rename "" 0 '^ROLLBACK_OK' "$OLD_UP"
run litellm-rollback.sh after-rename "" 0 '^ROLLBACK_OK' "$OLD_UP"
run litellm-rollback.sh step3-partial "" 0 '^ROLLBACK_OK' "$OLD_UP"
run litellm-rollback.sh after-old-removal "" 0 '^ROLLBACK_OK' "$OLD_UP"
run litellm-rollback.sh after-managed-db "" 0 '^ROLLBACK_OK' "$OLD_UP"
run litellm-rollback.sh both-managed "" 0 '^ROLLBACK_OK' "$OLD_UP"
run litellm-rollback.sh recovered "" 0 '^ROLLBACK_OK' "$OLD_UP"
run litellm-rollback.sh both-files-same "" 0 '^ROLLBACK_OK' 'files=docker-compose.yml,docker-compose.yml.disabled,$'

# Rollback hard stops: nothing guessed, cause named
run litellm-rollback.sh both-managed stop:litellm 1 '^ROLLBACK_FAILED: command failed.*docker stop -t 30 litellm' 'litellm=running litellm-db=running'
run litellm-rollback.sh after-managed-db rm:litellm-db 1 '^ROLLBACK_FAILED: command failed.*docker rm litellm-db' 'litellm-db=exited'
run litellm-rollback.sh after-rename ps 1 '^ROLLBACK_FAILED: docker ps failed' "$OLD_DOWN"
run litellm-rollback.sh after-rename info 1 '^ROLLBACK_FAILED: command failed.*docker info' "$OLD_DOWN"
run litellm-rollback.sh intruder "" 1 '^ROLLBACK_FAILED: running container\(s\) on litellm_pgdata: rogue-pg' 'rogue-pg=running'
run litellm-rollback.sh both-files-differ "" 1 '^ROLLBACK_FAILED: both docker-compose.yml and .disabled exist and differ' ''
run litellm-rollback.sh no-compose "" 1 '^ROLLBACK_FAILED: no compose file' ''
run litellm-rollback.sh after-rename compose 1 '^ROLLBACK_FAILED: command failed.*docker compose up -d' ''
run litellm-rollback.sh after-rename curl 1 '^ROLLBACK_FAILED: readiness did not report db connected' ''

# The anonymous-volume check must bite: a copy of the backup script without the tmpfs
# mount and without rm -v has to leave the helper's volume behind.
n=$((n + 1))
st="$WORK/case$n"
mkdir -p "$st/c" "$st/v" "$st/opt" "$WORK/mutant"
setup "$st" compose-running
sed -e '/--tmpfs \/var\/lib\/postgresql\/data/d' -e 's/docker rm -f -v/docker rm -f/' "$REPO/bin/litellm-cutover-backup.sh" >"$WORK/mutant/backup.sh"
ST=$st FAIL='' BACKUP_ROOT=$st/bk PATH="$HERE/bin:$PATH" bash "$WORK/mutant/backup.sh" >"$st/out" 2>&1
if [ -e "$st/anon/litellm-restore-check" ]; then
	echo "PASS mutant: backup without tmpfs and rm -v leaves the anonymous volume (check bites)"
else
	fails=$((fails + 1))
	echo "FAIL mutant: anonymous-volume check did not detect the leftover"
fi

echo "$((n - fails))/$n passed"
[ "$fails" -eq 0 ]
