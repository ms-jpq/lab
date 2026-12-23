#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."
umask 077

TARGET=./var/tmp/target

set -a
# shellcheck source=/dev/null
source -- ./.facts/.k8s.env
set +a

: "${AWS_ENDPOINT_URL_S3:?}"
: "${K8S_S3_URI:?}"

mkdir -p -- "$TARGET"

build.sh

exec -- ./var/nix/bin/s5cmd --endpoint-url "$AWS_ENDPOINT_URL_S3" sync --delete "$TARGET/" "${K8S_S3_URI%/}/"
