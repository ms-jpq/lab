#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

DIR="$1"
NAMESPACE="$2"
shift -- 2
COMPOSE="$DIR/docker-compose.yml"
export -- COMPOSE_PROJECT_NAME="$NAMESPACE"

read -r -d '' -- JQ_COMPOSE <<- 'JQ' || true
(.services[].environment | select(type == "object")) |=
  with_entries(if .value == null and env[.key] != null then .value = $uuid else . end)
JQ

YQ=(./var/nix/bin/gojq --yaml-input --yaml-output --arg namespace "$NAMESPACE" --arg uuid "$(uuidgen)")
KOMPOSE=(
  env -C "$DIR" -- "$PWD/var/nix/bin/kompose" convert
  --stdout
  --with-kompose-annotation=false
  --generate-network-policies
  --service-group-mode label
  --namespace "$NAMESPACE"
  --file -
)
SECRETS=("${YQ[@]}" --slurp --library-path ./k8s/libexec --from-file ./k8s/libexec/secrets.jq)
KUSTOMIZE=(./var/nix/bin/kustomize build --load-restrictor LoadRestrictionsNone -- ./k8s/kustomize)

printf -- '%s\n' "@ $NAMESPACE" >&2
{
  "${YQ[@]}" "$JQ_COMPOSE" < "$COMPOSE" | "${KOMPOSE[@]}" | "${SECRETS[@]}" | "${KUSTOMIZE[@]}"
  ./var/nix/bin/envsubst < ./k8s/traefik-policy.k8s.yml
  ./var/nix/bin/gojq --yaml-input --raw-output '.["x-networkpolicy"][]?' "$COMPOSE" | while IFS= read -r -- PEER; do
    PEER="$PEER" ./var/nix/bin/envsubst < ./k8s/peer.k8s.yml
  done
  printf -- '%s\n' '---'
  "${YQ[@]}" '.["x-k8s"][]?' < "$COMPOSE" | ./var/nix/bin/envsubst
}
