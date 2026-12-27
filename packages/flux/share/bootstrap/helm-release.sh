#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

ACTION="$1"
NAMESPACE="$2"
RELEASE="$3"
shift -- 3
exec {STDIN}<&0
set -- "/dev/fd/$STDIN" "$@"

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
  --rawfile source /dev/stdin
)

INDEX=0
for FILE in "$@"; do
  ARGV+=(--rawfile "$((INDEX++))" "$FILE")
done

case "$ACTION" in
helm-native)
  tar --create --sort=name --gzip --file=- --directory="$BOOTSTRAP/helm-wrapper" . | base64 --wrap=0
  ;;
flux-crd)
  printf -- '%s' "${ENV_K8S_CLUSTER:?}"
  ;;
*)
  set -x
  exit 2
  ;;
esac | "${ARGV[@]}"
