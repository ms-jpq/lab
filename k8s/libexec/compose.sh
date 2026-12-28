#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

case "$1" in
prep)
  CLUSTER="$2"
  TMP="$3"
  SRC="$4"

  if [[ -e $SRC/.disabled ]]; then
    exit 0
  fi
  DIR="$TMP/$CLUSTER/${SRC##*/}"
  cp -R --dereference -- "$SRC" "$DIR"

  RAND_HEX="$(find "$SRC" '(' -type f -or -type l ')' -print0 | xargs -0 --no-run-if-empty -- cat -- "./.facts/k8s/$CLUSTER.k8s.env" | b3sum --no-names --length 64 --)"
  TEMPLATES=(-type f '(' -name '.m4.env' -or -name '*.sec.m4.*' ')')
  find "$DIR" "${TEMPLATES[@]}" -exec sed -E -i "1i m4_define([SEC_RAND_HEX],[$RAND_HEX])m4_dnl" -- '{}' +
  ;;
render)
  DIR="$2"
  NAMESPACE="$3"

  COMPOSE="$DIR/docker-compose.yml"
  export -- COMPOSE_PROJECT_NAME="$NAMESPACE"

  YQ=(./var/nix/bin/gojq --yaml-input --yaml-output --library-path ./k8s/libexec --arg namespace "$NAMESPACE" --arg uuid "$(./var/nix/bin/uuid -v 4)")
  PREPARE=("${YQ[@]}" 'include "secrets"; mark_env_secrets')
  KOMPOSE=(
    env -C "$DIR" -- "$PWD/var/nix/bin/kompose" convert
    --stdout
    --with-kompose-annotation=false
    --generate-network-policies
    --service-group-mode label
    --namespace "$NAMESPACE"
    --file -
  )
  TRANSFORM=("${YQ[@]}" --slurp --from-file ./k8s/libexec/compose.jq)
  KUSTOMIZE=(./var/nix/bin/kustomize build --load-restrictor LoadRestrictionsNone -- ./k8s/kustomize/compose)

  printf -- '%s\n' "@ $NAMESPACE" >&2
  {
    "${PREPARE[@]}" < "$COMPOSE" | "${KOMPOSE[@]}" | "${TRANSFORM[@]}" | "${KUSTOMIZE[@]}"
    ./var/nix/bin/envsubst < ./k8s/traefik-policy.k8s.yml
    ./var/nix/bin/gojq --yaml-input --raw-output '.["x-networkpolicy"][]?' "$COMPOSE" | while IFS= read -r -- PEER; do
      PEER="$PEER" ./var/nix/bin/envsubst < ./k8s/peer.k8s.yml
    done
    printf -- '%s\n' '---'
    "${YQ[@]}" '.["x-k8s"][]?' < "$COMPOSE" | ./var/nix/bin/envsubst
  }
  ;;
*)
  set -x
  exit 2
  ;;
esac
