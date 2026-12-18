#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

exec -- k9s --logoless --insecure-skip-tls-verify --kubeconfig /etc/rancher/k3s/k3s.yaml "$@"
