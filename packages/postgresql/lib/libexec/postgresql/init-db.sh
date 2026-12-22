#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CLUSTER="$1"
PGDATA="$2"
BASE="${0%/*}"
OWNER=postgres

if [[ -f $PGDATA/PG_VERSION ]]; then
  test "$(< "$PGDATA/PG_VERSION")" = "${CLUSTER%%-*}"
  exit 0
fi

RUN=(
  runuser
  --user "$OWNER"
  --
)

# https://www.postgresql.org/docs/current/app-initdb.html
ARGV=(
  env
  --
  TZ=Etc/UTC
  LOCALE_ARCHIVE=/run/current-system/sw/lib/locale/locale-archive
  "$BASE/pg-path.sh" "$CLUSTER"
  initdb
  --auth-local=peer
  --auth-host=scram-sha-256
  --pgdata "$PGDATA"
  --locale-provider icu
  --icu-locale zh_Hans_CN
  --locale zh_CN.UTF-8
)

# https://www.postgresql.org/docs/current/config-setting.html
RUNTIME="/run/local/postgresql/$CLUSTER"
OPTIONS=(
  cluster_name="$CLUSTER"
  external_pid_file="$RUNTIME/postgresql.pid"
  hba_file=/etc/local/postgresql/pg_hba.conf
  ident_file=/etc/local/postgresql/pg_ident.conf
  listen_addresses=''
  timezone='Etc/UTC'
  unix_socket_directories="$RUNTIME"
  unix_socket_permissions='0220'
)

for OPTION in "${OPTIONS[@]}"; do
  ARGV+=(--set "$OPTION")
done

mkdir -p -- "${PGDATA%/*}"
if ! [[ -d $PGDATA ]]; then
  fs-alloc.sh "$PGDATA"
fi
chown -v -- "$OWNER:$OWNER" "$PGDATA"

"${RUN[@]}" "${ARGV[@]}"
"${RUN[@]}" mkdir -v -p -- "$PGDATA/conf.d"

if systemd-notify --booted; then
  systemctl start -- "1-postgresql@$CLUSTER"
  "$BASE/init-user.sh" "$CLUSTER"
fi
