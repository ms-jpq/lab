#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."

SRC="$1"
shift -- 1

export -- HELM_CACHE_HOME=./var/helm/cache
export -- HELM_CONFIG_HOME=./var/helm/config
export -- HELM_DATA_HOME=./var/helm/data
export -- KUBECONFIG="./.facts/$SRC.kubeconfig.yml.env"

exec -- ./var/nix/bin/helm --kube-insecure-skip-tls-verify "$@"
