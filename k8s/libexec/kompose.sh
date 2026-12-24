#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CLUSTER="$1"
TMP="$2"
DST="$3"
shift -- 3

if (($# == 0)); then
  find "$TMP/$CLUSTER" -mindepth 2 -maxdepth 2 -name docker-compose.yml -print0 | xargs --null --no-run-if-empty --max-args=1 --max-procs=0 -- "$0" "$CLUSTER" "$TMP" "$DST"
  exit 0
fi

FILE_IN="$1"
DIR="${FILE_IN%/*}"
NAMESPACE="komposed-${DIR##*/}"
KEEL="$(< "$TMP/apps/keel/annotations.json")"
UUID="$(uuidgen)"

read -r -d '' -- JQ_COMPOSE <<- 'JQ' || true
(.services[].environment | select(type == "object")) |=
  with_entries(if .value == null and env[.key] != null then .value = $uuid else . end)
JQ

read -r -d '' -- JQ_K8S <<- 'JQ' || true
.["x-k8s"][]?
| (.. | strings) |= (split("${COMPOSE_PROJECT_NAME}") | join($namespace))
JQ

YQ=(./var/nix/bin/gojq --yaml-input --yaml-output --arg namespace "$NAMESPACE")
DENV=(env -i ./var/nix/bin/denv -- "$DIR/.env")
CONV=(
  "${DENV[@]}"
  ./var/nix/bin/kompose convert
  --stdout
  --with-kompose-annotation=false
  --generate-network-policies
  --service-group-mode label
  --namespace "$NAMESPACE"
  --file "$DIR/kompose.yml"
)

printf -- '%s\n' "@ $NAMESPACE" >&2

HASHED="$(find "$DIR" -type f -exec cat -- '{}' + | b3sum --no-names --length 32 --)"
"${DENV[@]}" "${YQ[@]}" --arg uuid "$UUID" "$JQ_COMPOSE" < "$FILE_IN" > "$DIR/kompose.yml"
{
  printf -- '%s\n' '---'
  "${CONV[@]}" | "${DENV[@]}" "${YQ[@]}" --slurp --arg uuid "$UUID" --argjson keel "$KEEL" --arg hash "$HASHED" --from-file ./k8s/libexec/kompose.jq

  cat -- ./k8s/networkpolicy.k8s.yml | K8S_NAMESPACE="$NAMESPACE" envsubst
  printf -- '%s\n' '---'

  "${YQ[@]}" --from-file ./k8s/libexec/networkpolicy.jq < "$FILE_IN"
  printf -- '%s\n' '---'

  "${YQ[@]}" "$JQ_K8S" < "$FILE_IN"
} > "$DST/$NAMESPACE.yml"
