#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

DIR="$1"
DEFAULTS="$2"
shift -- 2

NAMESPACE="komposed-${DIR##*/}"
COMPOSE="$DIR/docker-compose.yml"
export -- COMPOSE_PROJECT_NAME="$NAMESPACE"

UUID="$(./var/nix/bin/uuid -v 4)"
YQ=(./var/nix/bin/gojq --yaml-input --yaml-output --library-path "${0%/*}" --arg namespace "$NAMESPACE" --arg uuid "$UUID")
PREPARE=("${YQ[@]}" 'include "secrets"; mark_env_secrets')
KOMPOSE=(
  env -C "$DIR" -- "$PWD/var/nix/bin/kompose" convert
  --stdout
  --with-kompose-annotation=true
  --generate-network-policies
  --service-group-mode label
  --namespace "$NAMESPACE"
  --file -
)
TRANSFORM=("${YQ[@]}" --slurp --from-file "${0%/*}/compose.jq")
KUSTOMIZE=(./var/nix/bin/kustomize build --load-restrictor LoadRestrictionsNone -- "$DEFAULTS")

printf -- '%s\n' "@ $NAMESPACE" >&2
"${PREPARE[@]}" < "$COMPOSE" | "${KOMPOSE[@]}" | "${KUSTOMIZE[@]}" | "${TRANSFORM[@]}"
./var/nix/bin/envsubst < ./k8s/traefik-policy.k8s.yml
./var/nix/bin/gojq --yaml-input --raw-output '.["x-networkpolicy"][]?' < "$COMPOSE" | while IFS= read -r -- PEER; do
  PEER="$PEER" ./var/nix/bin/envsubst < ./k8s/peer.k8s.yml
done
printf -- '%s\n' '---'
"${YQ[@]}" '.["x-k8s"][]?' < "$COMPOSE" | ./var/nix/bin/envsubst
