#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
umask 077

CLUSTER="$1"
CREDENTIAL="/var/lib/local/postgresql/$CLUSTER/init.user.cred"
NAME="postgresql-$CLUSTER"
ROLE="${CLUSTER#*'-'}"
shift -- 1

PSQL=(
  "${0%/*}/pg-path.sh" "$CLUSTER" psql
  --host "/run/local/postgresql/$CLUSTER"
  --username postgres
  --no-psqlrc
  --set=ON_ERROR_STOP=1
  --quiet
  --single-transaction
  --dbname postgres
  --no-align
  --tuples-only
  --file -
)

EXISTS="$(
  "${PSQL[@]}" --set=role="$ROLE" <<- 'SQL'
SELECT EXISTS (SELECT FROM pg_roles WHERE rolname = :'role');
SQL
)"

case "$EXISTS" in
t)
  exit 0
  ;;
f)
  ;;
*)
  set -x
  exit 2
  ;;
esac

if ! [[ -e $CREDENTIAL ]]; then
  PASSWORD="$(openssl rand -base64 64 | tr -d -- '\n' | tr -- '/' '-')"
  printf -- '%s\n' "$ROLE : $PASSWORD" | systemd-creds encrypt --uid=postgres --name="$NAME" - "$CREDENTIAL"
fi
sync -- "$CREDENTIAL" "${CREDENTIAL%/*}"
LINE="$(systemd-creds decrypt --uid=postgres --name="$NAME" "$CREDENTIAL" -)"

PASSWORD="${LINE#*' : '}"
[[ -n $PASSWORD ]]

PASSWORD="$PASSWORD" exec -- "${PSQL[@]}" --set=role="$ROLE" <<- 'SQL'
\getenv pass PASSWORD
CREATE USER :"role" PASSWORD :'pass';

GRANT CREATE ON SCHEMA public TO :"role";
SQL
