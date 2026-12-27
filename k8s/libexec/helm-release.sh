#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

SCRATCH="$1"
NAMESPACE="$2"
RELEASE="$3"
shift -- 3

SELF="$(dirname -- "$0")"

ARGV=(
  jq -e
  --raw-input
  --slurp
  --raw-output
  --from-file "$SELF/shard-secrets.jq"
  --arg bucket "${ENV_K8S_CLUSTER:?}"
  --arg namespace "$NAMESPACE"
  --arg release "$RELEASE"
)

cp -R -- "$SELF/../../packages/flux/share/flux/helm-wrapper/." "$SCRATCH"
for FILE in "$@"; do
  cat -- "$FILE"
  printf -- '\0'
done | "${ARGV[@]}"
