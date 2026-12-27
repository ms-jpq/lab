#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

ACTION="$1"
NAMESPACE="$2"
RELEASE="$3"
shift -- 3
set -- /dev/stdin "$@"

BOOTSTRAP="$(dirname -- "$0")"

ARGV=(
  jq -e
  --null-input
  --raw-output
  --from-file "$BOOTSTRAP/shard-secrets.jq"
  --arg action "$ACTION"
  --arg namespace "$NAMESPACE"
  --arg release "$RELEASE"
  --argjson count "$#"
)
case "$ACTION" in
helm-native)
  CHART="$(tar --create --sort=name --gzip --file=- --directory="$BOOTSTRAP/helm-wrapper" . | base64 --wrap=0)"
  ARGV+=(--arg source "${CHART:?}")
  ;;
flux-crd)
  : "${ENV_K3S_CLUSTER:?}"
  ARGV+=(--arg source "$ENV_K3S_CLUSTER")
  ;;
*)
  set -x
  exit 2
  ;;
esac

INDEX=0
for FILE in "$@"; do
  ARGV+=(--rawfile "$((INDEX++))" "$FILE")
done

exec -- "${ARGV[@]}"
