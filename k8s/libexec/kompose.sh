#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

TMP="$1"
DIR="$2"
NAMESPACE="$3"
shift -- 3
COMPOSE="$DIR/docker-compose.yml"
export -- COMPOSE_PROJECT_NAME="$NAMESPACE"
printf -- '%s\n' "@ $NAMESPACE" >&2

HASH="$(find "$DIR" -type f -exec cat -- '{}' + | b3sum --no-names --length 32 --)"
KEEL="$(< "$TMP/k8sinfra/keel/annotations.json")"
YQ=(./var/nix/bin/gojq --yaml-input --yaml-output --arg namespace "$NAMESPACE" --arg uuid "$(uuidgen)")

read -r -d '' -- JQ_COMPOSE <<- 'JQ' || true
(.services[].environment | select(type == "object")) |=
  with_entries(if .value == null and env[.key] != null then .value = $uuid else . end)
JQ

"${YQ[@]}" "$JQ_COMPOSE" < "$COMPOSE" > "$DIR/kompose.yml"

KOMPOSE=(
  ./var/nix/bin/kompose convert
  --stdout
  --with-kompose-annotation=false
  --generate-network-policies
  --service-group-mode label
  --namespace "$NAMESPACE"
  --file "$DIR/kompose.yml"
)

printf -- '%s\n' '---'
"${KOMPOSE[@]}" | "${YQ[@]}" --slurp --argjson keel "$KEEL" --arg hash "$HASH" --from-file ./k8s/libexec/kompose.jq

{
  cat -- ./k8s/networkpolicy.k8s.yml
  printf -- '%s\n' '---'
  "${YQ[@]}" --from-file ./k8s/libexec/extras.jq < "$COMPOSE"
} | ./var/nix/bin/envsubst
