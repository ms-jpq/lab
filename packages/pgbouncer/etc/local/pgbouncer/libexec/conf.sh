#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

SOURCE="${1:?}"
OUTPUT="${2:?}"

{
  tee -- <<- 'EOF'
[databases]
EOF

  sed -E -e '/^[[:space:]]*(#|$)/d' -- "$SOURCE" | while read -r CLUSTER || [[ -n $CLUSTER ]]; do
    DB="${CLUSTER#*'-'}"
    tee -- <<- EOF
$DB = dbname=postgres host=/run/local/postgresql/$CLUSTER
EOF
  done

} | sponge -- "$OUTPUT"
