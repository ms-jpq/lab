#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."

MODE="$1"
CLUSTER="$2"
TMP="$3"
DST="$4"
shift -- 4

WORKERS=(xargs --null --no-run-if-empty --max-args=1 --max-procs=0 -- ./k8s/libexec/compile.sh)
ARGS=("$CLUSTER" "$TMP" "$DST")
MANIFESTS="$TMP/manifests"
FACTS="$TMP/facts.env"

case "$MODE" in
compile)
  : "${SOPS_AGE_RECIPIENTS:?}"

  mkdir -- "$TMP/$CLUSTER" "$MANIFESTS"
  ./libexec/read-facts.sh "./.facts/$CLUSTER.k8s" > "$FACTS"

  cp -RL -- ./k8s/apps "$TMP/apps"
  ./libexec/render.sh --mode render --src ./k8s/apps --dst "$TMP/apps" --pubkey "" --credentials "$TMP/apps/*" --facts "$FACTS"

  {
    find "./clusters/$CLUSTER" -mindepth 1 -maxdepth 1 -type d -print0 | "${WORKERS[@]}" stage-one "${ARGS[@]}"
    ./libexec/render.sh --mode render --src "./clusters/$CLUSTER" --dst "$TMP/$CLUSTER" --pubkey "" --credentials "$TMP/$CLUSTER/*/.env" --facts "$FACTS"
  }

  ./k8s/libexec/kompose.sh "$CLUSTER" "$TMP" "$MANIFESTS"

  {
    cp -- "$TMP/apps"/*.yml "$MANIFESTS/"
    printf -- '%s\0' "$TMP/apps"/*/kustomization.yml | "${WORKERS[@]}" kustomize-one "${ARGS[@]}"
    printf -- '%s\0' "$TMP/apps"/*/Chart.yaml | "${WORKERS[@]}" helm-one "${ARGS[@]}"
  }

  find "$MANIFESTS" -name '*.yml' -print0 | "${WORKERS[@]}" encrypt-one "${ARGS[@]}"
  ;;
stage-one)
  SRC="$1"
  if [[ -e $SRC/.disabled ]]; then
    exit 0
  fi
  DIR="$TMP/$CLUSTER/${SRC##*/}"
  cp -RL -- "$SRC" "$DIR"
  RAND_HEX="$(find "$SRC" '(' -type f -or -type l ')' -print0 | xargs -0 --no-run-if-empty -- cat -- "./.facts/$CLUSTER.k8s.env" | b3sum --no-names --length 64 --)"
  find "$DIR" -type f -name '.m4.env' -exec sed -E -i "1i m4_define([SEC_RAND_HEX],[$RAND_HEX])m4_dnl" -- '{}' +
  ;;
kustomize-one)
  DIR="${1%/*}"
  ./var/nix/bin/kustomize build "$DIR" > "$MANIFESTS/${DIR##*/}.yml"
  ;;
helm-one)
  DIR="${1%/*}"
  APP="${DIR##*/}"
  ./var/nix/bin/helm dependency build "$DIR" >&2
  ./var/nix/bin/helm template "$APP" "$DIR" --namespace "$APP" --include-crds > "$MANIFESTS/$APP.yml"
  ;;
encrypt-one)
  FILE="$1"
  ./var/nix/bin/sops encrypt --unencrypted-regex '^(apiVersion|kind|metadata)$' "$FILE" > "$DST/${FILE##*/}"
  ;;
*)
  set -x
  exit 2
  ;;
esac
