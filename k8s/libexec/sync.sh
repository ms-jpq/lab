#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."
umask 077

CLUSTER="$1"
TMP="$2"
DST="$3"
shift -- 3

if [[ ${RECUR:-} != 1 ]]; then
  mkdir -p -- "$TMP" "$DST"
  trap 'rm -rf -- "$TMP" "$DST"' EXIT

  RECUR=1 ./var/nix/bin/denv -- ./.facts/k8s/.env ./k8s/libexec/sync.sh "$CLUSTER" "$TMP" "$DST"
  exit 0
fi

: "${SEC_FLUX_K8S_S3_ENDPOINT:?}"
K8S_S3_BUCKET='flux'

./k8s/libexec/compile.sh "$CLUSTER" "$TMP" "$DST"
GODEBUG="tlsmlkem=1" exec -- ./var/nix/bin/s5cmd --endpoint-url "$SEC_FLUX_K8S_S3_ENDPOINT" sync --delete "$DST/" "s3://$K8S_S3_BUCKET/${CLUSTER:?}/"
