#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

ACTION="$1"
SCRATCH="$2"
NAMESPACE="$3"
RELEASE="$4"
shift -- 4

SELF="$(dirname -- "$0")"

ARGV=(
  jq -e
  --raw-input
  --slurp
  --raw-output
  --from-file "$SELF/shard-secrets.jq"
  --arg action "$ACTION"
  --arg namespace "$NAMESPACE"
  --arg release "$RELEASE"
)

cp -R -- "$SELF/../flux/helm-wrapper/." "$SCRATCH"
{
  for FILE in /dev/stdin "$@"; do
    cat -- "$FILE"
    printf -- '\0'
  done

  case "$ACTION" in
  helm-native)
    tar --create --sort name --gzip --file - --directory "$SCRATCH" . | base64 --wrap=0
    ;;
  flux-crd)
    printf -- '%s' "${ENV_K8S_CLUSTER:?}"
    ;;
  *)
    set -x
    exit 2
    ;;
  esac
} | "${ARGV[@]}"
