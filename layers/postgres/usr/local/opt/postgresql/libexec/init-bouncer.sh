#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

INI="$1"
shift -- 1

{
  tee -- <<- 'EOF'
[databases]
EOF

  for CLUSTER in "$@"; do
    DB="${CLUSTER#*'-'}"
    tee -- <<- EOF
$DB = dbname=postgres host=/run/local/postgresql/$CLUSTER
EOF
  done

} > "$INI"

/usr/local/libexec/try-reload.sh 0-pgbouncer.service
