#!/usr/bin/env bash
# Cutover backup gate for the /opt/litellm compose stack (design §6, mission
# 2026-11-28-litellm-local). Owner-run, before `make play-litellm` adopts the volume.
#
#   bin/litellm-cutover-backup.sh   -> "BACKUP_OK <dir>", both compose containers left STOPPED
#
# Stops the app, records row counts, dumps the DB and proves the dump by restoring it
# into a throwaway Postgres (no network, no volume), stops the DB, archives the volume
# cold, copies /opt/litellm, writes SHA256SUMS. Any failure: ABORT, nothing removed,
# the original stack restarted and VERIFIED, or "automatic recovery FAILED" + the owner
# action. Prints no secret: docker exec uses the DB's local socket.
# Env (tests only): BACKUP_ROOT (default ~/backups/litellm).
set -Eeuo pipefail
PG='postgres@sha256:81e77a4833487b8132fe4b00bedd39dc3f74b8641e387f19312a48f7de218c2e'
APP=litellm-litellm-1 DB=litellm-db-1 VOL=litellm_pgdata CHECK=litellm-restore-check
READY_URL=http://127.0.0.1:4000/health/readiness
B=${BACKUP_ROOT:-$HOME/backups/litellm}/$(date +%Y%m%d-%H%M%S)
umask 077
mkdir -p "$B"
chmod 700 "$B"

# Over TCP: the image's first-start init server listens on the socket only and is
# then shut down; a socket probe can succeed against it (seen on the smoke VM).
db_ready() { # bounded: 60 x 1 s
	for _ in $(seq 60); do
		docker exec "$1" pg_isready -h 127.0.0.1 -U litellm -d litellm -q && return 0
		sleep 1
	done
	return 1
}
app_ready() { # bounded: 90 x 1 s; readiness must report the DB connected
	for _ in $(seq 90); do
		curl -fsS -m 2 "$READY_URL" 2>/dev/null | grep -q '"db":"connected"' && return 0
		sleep 1
	done
	return 1
}
running() { [ "$(docker container inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ]; }

abort() { # every step is checked; success is only claimed after verification
	trap - ERR
	set +e
	docker rm -f -v "$CHECK" >/dev/null 2>&1
	local db_ok=no app_ok=no
	docker start "$DB" >/dev/null && db_ready "$DB" && db_ok=yes
	[ "$db_ok" = yes ] && docker start "$APP" >/dev/null && app_ready && running "$DB" && running "$APP" && app_ok=yes
	if [ "$app_ok" = yes ]; then
		echo "ABORT: backup failed; original stack VERIFIED running (db ready, readiness db connected); nothing removed; files kept in $B" >&2
	else
		echo "ABORT: backup failed AND automatic recovery FAILED (db_ready=$db_ok, app_ready=$app_ok); nothing removed; files kept in $B" >&2
		echo "OWNER ACTION: cd /opt/litellm && direnv exec . docker compose up -d && docker compose ps && curl -s $READY_URL" >&2
		echo "  expected {\"status\":\"healthy\",\"db\":\"connected\"}; if the DB does not start: docker logs --tail 50 $DB; do not delete $VOL" >&2
	fi
	exit 1
}
trap abort ERR

running "$DB"
running "$APP" # 0. preconditions
COUNTS="select 'tokens',count(*) from \"LiteLLM_VerificationToken\" union all
select 'users',count(*) from \"LiteLLM_UserTable\" union all select 'spend',count(*) from \"LiteLLM_SpendLogs\"
union all select 'teams',count(*) from \"LiteLLM_TeamTable\" union all select 'models',count(*) from \"LiteLLM_ProxyModelTable\"
union all select 'creds',count(*) from \"LiteLLM_CredentialsTable\" union all select 'migrations',count(*) from _prisma_migrations order by 1;"

docker stop -t 30 "$APP" # 1. quiesce writes
docker exec "$DB" psql -U litellm -d litellm -XAtq -c "$COUNTS" >"$B/counts-before.txt"
[ -s "$B/counts-before.txt" ]
docker exec "$DB" pg_dump -U litellm -d litellm -Fc >"$B/litellm.dump.partial" # 2. dump
[ -s "$B/litellm.dump.partial" ]

# Data on a tmpfs (bounded): the image declares PGDATA as a VOLUME, and an anonymous
# volume would keep a restored copy of the data after removal. rm -v as well.
docker run -d --name "$CHECK" --pull never --network none \
	--tmpfs /var/lib/postgresql/data:rw,size=1g \
	-e POSTGRES_HOST_AUTH_METHOD=trust -e POSTGRES_USER=litellm -e POSTGRES_DB=litellm "$PG" >/dev/null
db_ready "$CHECK" # 3. disposable restore
docker exec -i "$CHECK" pg_restore -U litellm -d litellm --exit-on-error --no-owner <"$B/litellm.dump.partial"
docker exec "$CHECK" psql -U litellm -d litellm -XAtq -c "$COUNTS" >"$B/counts-restored.txt"
cmp "$B/counts-before.txt" "$B/counts-restored.txt"
docker rm -f -v "$CHECK" >/dev/null
mv "$B/litellm.dump.partial" "$B/litellm.dump"

docker stop -t 60 "$DB"          # 4. cold archive
if running "$DB"; then false; fi # DB really stopped
# Root in the helper reads the Postgres files; the archive is then given to the
# invoking user (0600), who checksums it in step 6 (seen on the smoke VM).
docker run --rm --pull never --network none --entrypoint sh \
	-e OWNER="$(id -u):$(id -g)" -v "$VOL":/data:ro -v "$B":/backup "$PG" -c \
	'set -e; umask 077; tar czf /backup/pgdata.tar.gz.partial -C /data .
   gzip -t /backup/pgdata.tar.gz.partial; tar tzf /backup/pgdata.tar.gz.partial > /dev/null
   chown "$OWNER" /backup/pgdata.tar.gz.partial
   mv /backup/pgdata.tar.gz.partial /backup/pgdata.tar.gz'
cp -a /opt/litellm "$B/opt-litellm"                                     # 5. files (.envrc: pass paths only)
sha256sum "$B/litellm.dump" "$B/pgdata.tar.gz" >"$B/SHA256SUMS.partial" # 6. checksums
sha256sum -c --quiet "$B/SHA256SUMS.partial"
mv "$B/SHA256SUMS.partial" "$B/SHA256SUMS"
trap - ERR          # every gate passed
echo "BACKUP_OK $B" # stack is left STOPPED on purpose: next step is the cutover
