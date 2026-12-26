#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CLUSTER="$1"
TMP="$2"
DST="$3"
shift -- 3

if (($# == 0)); then
  XARGS=(xargs --null --no-run-if-empty --replace='{}' --max-procs=0 --)
  WORKER=(env -i PATH="$PATH" ./var/nix/bin/denv -- '{}/.env' "$0" "$CLUSTER" "$TMP" "$DST" '{}')
  find "$TMP/$CLUSTER" -mindepth 2 -maxdepth 2 -name docker-compose.yml -printf '%h\0' | "${XARGS[@]}" "${WORKER[@]}"
  exit 0
fi

DIR="$1"
COMPOSE="$DIR/docker-compose.yml"
NAMESPACE="komposed-${DIR##*/}"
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

exec > "$DST/$NAMESPACE.yml"

printf -- '%s\n' '---'
"${KOMPOSE[@]}" | "${YQ[@]}" --slurp --argjson keel "$KEEL" --arg hash "$HASH" --from-file ./k8s/libexec/kompose.jq

{
  cat -- ./k8s/networkpolicy.k8s.yml
  printf -- '%s\n' '---'
  "${YQ[@]}" --from-file ./k8s/libexec/extras.jq < "$COMPOSE"
} | ./var/nix/bin/envsubst
