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
MANIFESTS="$TMP/manifests"
FACTS="$TMP/facts.env"
CREDENTIALS='*/@(.env|*.sec.*)'

export -- SOPS_AGE_RECIPIENTS
case "$MODE" in
compile)
  SOPS_AGE_RECIPIENTS="$(./var/nix/bin/gpg --batch --quiet --decrypt -- ".encrypted/$CLUSTER.sops.agekey.asc" | ./var/nix/bin/age-keygen -y)"

  mkdir -- "$TMP/$CLUSTER" "$MANIFESTS"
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

  ./k8s/libexec/kompose.sh "$CLUSTER" "$TMP" "$MANIFESTS"

  {
    for FILE in "$TMP/k8sinfra"/*.yaml; do
      APP="${FILE##*/}"
      cp -- "$FILE" "$MANIFESTS/${APP%.yaml}.yml"
    done
    printf -- '%s\0' "$TMP/k8sinfra"/*/kustomization.yaml | "${XARGS[@]}" kustomize-one "${ARGS[@]}"
    printf -- '%s\0' "$TMP/k8sinfra"/*/Chart.yaml | "${XARGS[@]}" helm-one "${ARGS[@]}"
  }

  find "$MANIFESTS" -name '*.yml' -print0 | "${XARGS[@]}" encrypt-one "${ARGS[@]}"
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
kustomize-one)
  DIR="${1%/*}"
  ./var/nix/bin/kustomize build "$DIR" > "$MANIFESTS/${DIR##*/}.yml"
  ;;
helm-one)
  DIR="${1%/*}"
  APP="${DIR##*/}"
  read -r -d '' NEEDS_NAMESPACE << 'JQ' || true
any(.[]; .metadata.namespace == $ns)
and (any(.[]; .kind == "Namespace" and .metadata.name == $ns) | not)
JQ

  ./var/nix/bin/helm dependency build "$DIR" >&2
  ./var/nix/bin/helm template --include-crds --namespace "$APP" --values "$DIR/values.yaml" -- "$APP" "$DIR" > "$MANIFESTS/$APP.yml"
  if ./var/nix/bin/gojq --yaml-input --slurp --exit-status --arg ns "$APP" "$NEEDS_NAMESPACE" "$MANIFESTS/$APP.yml" > /dev/null; then
    NAMESPACE="$APP" ./var/nix/bin/envsubst < ./k8s/namespace.k8s.yml >> "$MANIFESTS/$APP.yml"
  fi
  ;;
encrypt-one)
  FILE="$1"
  APP="${FILE##*/}"
  APP="${APP%.yml}"

  ./var/nix/bin/gojq --yaml-input --compact-output --raw-output 'select(. != null) | "---", .' "$FILE" | ./packages/flux/share/bootstrap/helm-release.sh kube-system "$APP" | ./var/nix/bin/gojq --yaml-input --raw-output '.kind + "\t" + tojson' | while IFS=$'\t' read -r -- KIND OBJECT; do
    case "$KIND" in
    Secret)
      ./var/nix/bin/sops encrypt --input-type json --output-type yaml --encrypted-regex '^data$' -- /dev/stdin <<< "$OBJECT"
      ;;
    HelmChart)
      printf -- '---\n%s\n' "$OBJECT"
      ;;
    *)
      set -x
      exit 2
      ;;
    esac
  done > "$DST/$APP.yaml"
  ;;
*)
  set -x
  exit 2
  ;;
esac
