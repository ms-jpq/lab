#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

CLUSTER="$1"
if [[ ${RECUR:-} != 1 ]]; then
  DENV=(./var/nix/bin/denv --)
  RECUR=1 exec -- "${DENV[@]}" ./.facts/.k8s.env "${DENV[@]}" "./.facts/$CLUSTER.k8s.flux.env" ./k8s/bootstrap.sh "$CLUSTER"
fi

: "${K8S_S3_ENDPOINT:?}"
: "${K8S_S3_BUCKET:?}"

K8S_S3_ENDPOINT="${K8S_S3_ENDPOINT#https://}"
RO_AWS_ACCESS_KEY_ID="$(printf -- '%s' "${RO_AWS_ACCESS_KEY_ID:?}" | ./var/nix/bin/base64 -w 0)"
RO_AWS_SECRET_ACCESS_KEY="$(printf -- '%s' "${RO_AWS_SECRET_ACCESS_KEY:?}" | ./var/nix/bin/base64 -w 0)"
SOPS_AGE_KEY="$(./var/nix/bin/base64 -w 0 < "./.facts/$CLUSTER.agekey")"
KUBECTL=(./var/nix/bin/kubectl --kubeconfig "./.facts/$CLUSTER.k8s.yml.env")
APPLY=("${KUBECTL[@]}" apply -f -)

"${APPLY[@]}" < ./k8s/bootstrap.yml
export -- CLUSTER SOPS_AGE_KEY
./var/nix/bin/envsubst < ./k8s/bootstrap.sec.yml | "${APPLY[@]}"
./packages/unix/bin/m4.sh "-DENV_K3S_CLUSTER=$CLUSTER" -- ./apps/flux.m4.yaml | "${APPLY[@]}"
