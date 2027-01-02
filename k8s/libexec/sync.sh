#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."
umask 077

CLUSTER="$1"
shift -- 1

if [[ ${RECUR:-} != 1 ]]; then
  RECUR=1 exec -- ./var/nix/bin/denv -- ./.facts/k8s/.env ./k8s/libexec/sync.sh "$CLUSTER"
fi

: "${SEC_FLUX_K8S_S3_ENDPOINT:?}"
K8S_S3_BUCKET='flux'
TMP="$(mktemp -d -- "./var/tmp/${CLUSTER:?}.XXXXXXXX")"
trap 'rm -rf -- "$TMP" || exit 1' EXIT

./k8s/libexec/compile.sh "$CLUSTER" "$TMP"
GODEBUG="tlsmlkem=1" ./var/nix/bin/s5cmd --endpoint-url "$SEC_FLUX_K8S_S3_ENDPOINT" sync --delete "$TMP/output/" "s3://$K8S_S3_BUCKET/$CLUSTER/"
