#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."

MODE="$1"
CLUSTER="$2"
TMP="$3"
DST="$4"
shift -- 4

XARGS=(xargs --null --no-run-if-empty --max-args=1 --max-procs=0 -- ./k8s/libexec/compile.sh)
ARGS=("$CLUSTER" "$TMP" "$DST")
FACTS="$TMP/facts.env"
CREDENTIALS='*/@(.env|*.sec.*)'

export -- SOPS_AGE_RECIPIENTS
case "$MODE" in
compile)
  SOPS_AGE_RECIPIENTS="$(./var/nix/bin/gpg --batch --quiet --decrypt -- ".encrypted/$CLUSTER.sops.agekey.asc" | ./var/nix/bin/age-keygen -y)"

  mkdir -- "$TMP/$CLUSTER"
  {
    ./libexec/read-facts.sh "./.facts/$CLUSTER.k8s"
    printf -- 'ENV_K3S_CLUSTER=%s\n' "$CLUSTER"
  } > "$FACTS"

  cp -R --dereference -- ./k8sinfra "$TMP/k8sinfra"
  ./libexec/render.sh --mode render --src ./k8sinfra --dst "$TMP/k8sinfra" --pubkey "" --credentials "$CREDENTIALS" --facts "$FACTS"

  {
    find "./clusters/$CLUSTER" -mindepth 1 -maxdepth 1 -type d -print0 | "${XARGS[@]}" prep-compose "${ARGS[@]}"
    ./libexec/render.sh --mode render --src "./clusters/$CLUSTER" --dst "$TMP/$CLUSTER" --pubkey "" --credentials "$CREDENTIALS" --facts "$FACTS"
  }

  {
    find "$TMP/$CLUSTER" -mindepth 2 -maxdepth 2 -name docker-compose.yml -print0
    printf -- '%s\0' "$TMP/k8sinfra"/*.yaml "$TMP/k8sinfra"/*/kustomization.yaml "$TMP/k8sinfra"/*/Chart.yaml
  } | "${XARGS[@]}" release-one "${ARGS[@]}"
  ;;
prep-compose)
  SRC="$1"
  if [[ -e $SRC/.disabled ]]; then
    exit 0
  fi
  DIR="$TMP/$CLUSTER/${SRC##*/}"
  cp -R --dereference -- "$SRC" "$DIR"

  RAND_HEX="$(find "$SRC" '(' -type f -or -type l ')' -print0 | xargs -0 --no-run-if-empty -- cat -- "./.facts/$CLUSTER.k8s.env" | b3sum --no-names --length 64 --)"
  TEMPLATES=(-type f '(' -name '.m4.env' -or -name '*.sec.m4.*' ')')
  find "$DIR" "${TEMPLATES[@]}" -exec sed -E -i "1i m4_define([SEC_RAND_HEX],[$RAND_HEX])m4_dnl" -- '{}' +
  ;;
release-one)
  FILE="${1##*/}"
  DIR="${1%/*}"
  APP="${DIR##*/}"
  YQ=(./var/nix/bin/gojq --yaml-input --raw-output)
  COMPACT=("${YQ[@]}" --compact-output)
  RESOURCES='.'

  case "$FILE" in
  docker-compose.yml)
    APP="komposed-$APP"
    RENDER=(env -i PATH="$PATH" ./var/nix/bin/denv -- "$DIR/.env" ./k8s/libexec/kompose.sh "$TMP" "$DIR" "$APP")
    ;;
  kustomization.yaml)
    RENDER=(./var/nix/bin/kustomize build "$DIR")
    ;;
  Chart.yaml)
    ./var/nix/bin/helm dependency build "$DIR" >&2
    RENDER=(./var/nix/bin/helm template --include-crds --namespace "$APP" --values "$DIR/values.yaml" -- "$APP" "$DIR")
    COMPACT+=(--slurp --arg ns "$APP")

    read -r -d '' RESOURCES << 'JQ' || true
.[],
(select(any(.[]; .metadata.namespace == $ns))
 | select(any(.[]; .kind == "Namespace" and .metadata.name == $ns) | not)
 | {apiVersion: "v1", kind: "Namespace", metadata: {name: $ns}})
JQ
    ;;
  *.yaml)
    APP="${FILE%.yaml}"
    RENDER=(cat -- "$1")
    ;;
  *)
    set -x
    exit 2
    ;;
  esac

  COMPACT+=("($RESOURCES) | select(. != null) | \"---\", .")
  RELEASE=(./packages/flux/share/bootstrap/helm-release.sh kube-system "$APP")

  "${RENDER[@]}" | "${COMPACT[@]}" | "${RELEASE[@]}" | "${YQ[@]}" '.kind + "\t" + tojson' | while IFS=$'\t' read -r -- KIND OBJECT; do
    if [[ $KIND == Secret ]]; then
      printf -- '%s\n' "$OBJECT" | ./var/nix/bin/sops encrypt --input-type json --output-type yaml --encrypted-regex '^data$' -- /dev/stdin
    else
      printf -- '---\n%s\n' "$OBJECT"
    fi
  done > "$DST/$APP.yaml"
  ;;
*)
  set -x
  exit 2
  ;;
esac
