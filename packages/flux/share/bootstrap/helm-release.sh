#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

NAMESPACE="$1"
RELEASE="$2"
shift -- 2
set -- /dev/stdin "$@"

BOOTSTRAP="$(dirname -- "$0")"
CHART="$(tar --create --sort=name --gzip --file=- --directory="$BOOTSTRAP/helm" . | base64 --wrap=0)"

ARGS=(--argjson count "$#")
INDEX=0
for FILE in "$@"; do
  ARGS+=(--rawfile "$((INDEX++))" "$FILE")
done

exec -- jq -e --null-input --raw-output --arg namespace "$NAMESPACE" --arg release "$RELEASE" --arg chart "$CHART" "${ARGS[@]}" --from-file "$BOOTSTRAP/shard-secrets.jq"
