#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CLUSTER="$1"
TMP="$2"
DST="$3"
shift -- 3

if (($# == 0)); then
  XARGS=(xargs --null --no-run-if-empty --replace='{}' --max-procs=0 -- env -i PATH="$PATH" ./var/nix/bin/denv -- '{}/.env')
  find "$TMP/$CLUSTER" -mindepth 2 -maxdepth 2 -name docker-compose.yml -printf '%h\0' | "${XARGS[@]}" "$0" "$CLUSTER" "$TMP" "$DST" '{}'
  exit 0
fi

DIR="$1"
FILE_IN="$DIR/docker-compose.yml"
NAMESPACE="komposed-${DIR##*/}"
KEEL="$(< "$TMP/apps/keel/annotations.json")"
UUID="$(uuidgen)"

read -r -d '' -- JQ_COMPOSE <<- 'JQ' || true
(.services[].environment | select(type == "object")) |=
  with_entries(if .value == null and env[.key] != null then .value = $uuid else . end)
JQ

YQ=(./var/nix/bin/gojq --yaml-input --yaml-output --arg namespace "$NAMESPACE")
CONV=(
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
"${YQ[@]}" --arg uuid "$UUID" "$JQ_COMPOSE" < "$FILE_IN" > "$DIR/kompose.yml"
{
  printf -- '%s\n' '---'
  "${CONV[@]}" | "${YQ[@]}" --slurp --arg uuid "$UUID" --argjson keel "$KEEL" --arg hash "$HASHED" --from-file ./k8s/libexec/kompose.jq

  {
    cat -- ./k8s/networkpolicy.k8s.yml
    printf -- '%s\n' '---'
    "${YQ[@]}" --from-file ./k8s/libexec/networkpolicy.jq < "$FILE_IN"
    printf -- '%s\n' '---'
    "${YQ[@]}" '.["x-k8s"][]?' < "$FILE_IN"
  } | COMPOSE_PROJECT_NAME="$NAMESPACE" ./var/nix/bin/envsubst
} > "$DST/$NAMESPACE.yml"
