#!/usr/bin/env bash
# Return to the /opt/litellm compose stack after a failed or abandoned cutover
# (design §7, mission 2026-11-28-litellm-local). Owner-run: `docker compose` needs
# the secrets from `pass` through direnv. Safe at any point after BACKUP_OK.
#
#   bin/litellm-rollback.sh   -> "ROLLBACK_OK ...", or "ROLLBACK_FAILED: <cause>" + owner action
#
# State-driven and re-runnable: removes the managed litellm/litellm-db containers that
# exist (app first), refuses an unknown container on the volume, restores the compose
# file name, starts the compose stack and verifies it (bounded waits).
# Env (tests only): LITELLM_COMPOSE_DIR (default /opt/litellm).
set -Eeuo pipefail
VOL=litellm_pgdata D=${LITELLM_COMPOSE_DIR:-/opt/litellm}
OLD_APP=litellm-litellm-1 OLD_DB=litellm-db-1
READY_URL=http://127.0.0.1:4000/health/readiness
fail() {
	echo "ROLLBACK_FAILED: $*" >&2
	echo "OWNER ACTION: inspect with docker ps -a --filter volume=$VOL and ls -l $D; fix the named cause, then re-run this script (it is state-driven and re-runnable). Data damaged: restore paths in design §6." >&2
	exit 1
}
trap 'fail "command failed at line $LINENO: $BASH_COMMAND"' ERR

present() { # 0 = exists, 1 = genuinely absent; a docker error is fatal, never read as "absent"
	local out
	out=$(docker ps -a --filter "name=^/$1\$" --format '{{.Names}}') || fail "docker ps failed for $1"
	[ "$out" = "$1" ]
}
running() { [ "$(docker container inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ]; }

docker info >/dev/null # 0. daemon reachable
pgrep -f 'ansible-playbook.*playbook.yml' >/dev/null && fail "an ansible-playbook run is still active"

# 1. managed containers, app first: stop + remove those that exist; real errors are fatal (ERR trap)
if present litellm; then
	docker stop -t 30 litellm >/dev/null
	docker rm litellm >/dev/null
fi
if present litellm-db; then
	docker stop -t 60 litellm-db >/dev/null
	docker rm litellm-db >/dev/null
fi
present litellm && fail "managed app still present"
present litellm-db && fail "managed db still present"

# 2. no running container other than the original DB may use the volume
users=$(docker ps --filter volume=$VOL --format '{{.Names}}') || fail "docker ps failed for $VOL"
others=$(printf '%s\n' "$users" | grep -vx "$OLD_DB" || true)
[ -z "$others" ] || fail "running container(s) on $VOL: $others"

# 3. compose file: keep, restore, or stop on ambiguity
if [ -f "$D"/docker-compose.yml ] && [ -f "$D"/docker-compose.yml.disabled ]; then
	cmp -s "$D"/docker-compose.yml "$D"/docker-compose.yml.disabled ||
		fail "both docker-compose.yml and .disabled exist and differ: owner decides"
elif [ -f "$D"/docker-compose.yml.disabled ]; then
	mv "$D"/docker-compose.yml.disabled "$D"/docker-compose.yml
elif [ ! -f "$D"/docker-compose.yml ]; then
	fail "no compose file: restore it from <backup>/opt-litellm/docker-compose.yml"
fi

# 4. recreate (or start) the original stack; compose reuses the labelled volume and network
cd "$D"
direnv exec . docker compose up -d

# 5. verify, bounded; success is printed only after every check
for _ in $(seq 60); do
	docker exec $OLD_DB pg_isready -h 127.0.0.1 -U litellm -d litellm -q && break
	sleep 1
done
docker exec $OLD_DB pg_isready -h 127.0.0.1 -U litellm -d litellm -q
ok=no
for _ in $(seq 90); do
	curl -fsS -m 2 $READY_URL 2>/dev/null | grep -q '"db":"connected"' && {
		ok=yes
		break
	}
	sleep 1
done
[ "$ok" = yes ] || fail "readiness did not report db connected within 90 s"
running $OLD_APP
running $OLD_DB
[ "$(docker ps --filter volume=$VOL --format '{{.Names}}')" = "$OLD_DB" ] || fail "unexpected container set on $VOL"
trap - ERR
echo "ROLLBACK_OK: original compose stack running, readiness db connected"
