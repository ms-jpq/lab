#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

SOURCE="${1:?}"
OUTPUT="${2:?}"

{
  tee -- <<- 'EOF'
[databases]
EOF

  read-list.sh "$SOURCE" | while read -r CLUSTER; do
    DB="${CLUSTER#*'-'}"
    tee -- <<- EOF
$DB = dbname=postgres host=/run/local/postgresql/$CLUSTER
EOF
  done

} | sponge -- "$OUTPUT"
