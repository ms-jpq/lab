#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
umask 077

CLUSTER="$1"
SHADOW="/var/lib/local/postgresql/$CLUSTER/init.user"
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

if [[ -n ${NUKE:-} ]]; then
  "${PSQL[@]}" --set=role="$ROLE" <<- 'SQL'
DROP USER IF EXISTS :"role";
SQL
fi

read -r -d '' -- USERS <<- 'SQL' || true
SELECT
  JSON_AGG(usename)
FROM
  pg_shadow;
SQL

if "${PSQL[@]}" <<< "$USERS" | jq --exit-status --arg role "$ROLE" '.[] | select(. == $role)'; then
  exit 0
fi

PASSWORD="$(openssl rand -base64 64 | tr -d -- '\n' | tr -- '/' '-')"
export -- PASSWORD

"${PSQL[@]}" --set=role="$ROLE" <<- 'SQL'
\getenv pass PASSWORD
CREATE USER :"role" PASSWORD :'pass';

GRANT CREATE ON SCHEMA public TO :"role";
SQL

printf -- '%s\n' "$ROLE : $PASSWORD" | runuser --user postgres -- sponge -- "$SHADOW"
