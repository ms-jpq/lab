#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

CLUSTER="$1"
TMP="$2"
DIR="$3"
shift -- 3

NAME="${DIR##*/}"
WRAPPER="$DIR/helm-wrapper"
OUTPUT="$TMP/pending"
MANIFEST="$OUTPUT/manifests/$NAME.yaml"
KUSTOMIZE="$PWD/var/nix/bin/kustomize"
COMMON=("$KUSTOMIZE" build --load-restrictor LoadRestrictionsNone -- "$TMP/common")
YQ=(./var/nix/bin/gojq --yaml-input --raw-output 'select(. != null) | .kind + "\t" + tojson')
ENCRYPT=(./var/nix/bin/sops encrypt --input-type json --output-type yaml --encrypted-regex '^data$' -- /dev/stdin)

TEMPLATES=("$DIR"/**/.m4.env "$DIR"/**/*.sec.m4.*)
if ((${#TEMPLATES[@]})); then
  RAND_HEX="$(find "$DIR" -type f -exec cat -- "./.facts/k8s/$CLUSTER.k8s.env" '{}' + | b3sum --no-names --length 64 --)"
  sed -E -i -e "1i m4_define([SEC_RAND_HEX],[$RAND_HEX])m4_dnl" -- "${TEMPLATES[@]}"
fi
./libexec/render.sh --mode render --src . --dst "$DIR" --pubkey "" --credentials '*/@(.env|*.sec.*)' --facts "$TMP/facts.env"

mkdir -- "$WRAPPER" "$WRAPPER/crds"
cp -R -- ./packages/flux/share/flux/helm-wrapper/{Chart.yaml,templates} "$WRAPPER/"
RESOURCES="$(mktemp -- "$DIR/resources.XXXXXXXX")"

{
  if [[ -f $DIR/docker-compose.yml ]]; then
    DOTENV=-
    if [[ -f $DIR/.env ]]; then
      DOTENV="$DIR/.env"
    fi
    env -i PATH="$PATH" ./var/nix/bin/denv -- "$DOTENV" "${0%/*}/compose.sh" "$DIR" "$TMP/compose"
  fi
  NAME="$NAME" CLUSTER="$CLUSTER" ./var/nix/bin/envsubst < ./k8s/helm-release.k8s.yml
} | "${COMMON[@]}" | if [[ -f $DIR/kustomization.yaml ]]; then
  BASE="$(mktemp -- "$DIR/common.XXXXXXXX")"
  cat > "$BASE"
  env -C "$DIR" -- "$KUSTOMIZE" edit add resource "${BASE##*/}"
  "$KUSTOMIZE" build --enable-helm --helm-command "$PWD/var/nix/bin/helm" -- "$DIR"
else
  tee
fi | "${YQ[@]}" | while IFS=$'\t' read -r -- KIND OBJECT; do
  case "$KIND" in
  CustomResourceDefinition)
    printf -- '---\n%s\n' "$OBJECT" >> "$WRAPPER/crds/bundle.yaml"
    ;;
  HelmRelease)
    NAME="$NAME" ./var/nix/bin/gojq --exit-status --yaml-output 'select(.metadata.name == env.NAME) | .metadata.namespace = "flux-system"' <<< "$OBJECT" > "$MANIFEST"
    ;;
  *)
    printf -- '---\n%s\n' "$OBJECT"
    ;;
  esac
done > "$RESOURCES"

read -r -d '' -- SECRET << 'JQ' || true
{
  apiVersion: "v1",
  kind: "Secret",
  metadata: {name: $name, namespace: "flux-system"},
  data: {"secrets.yaml": ({resources: .} | tojson | @base64)}
}
JQ

test -s "$MANIFEST"
{
  printf -- '%s\n' '---'
  ./var/nix/bin/jq --exit-status --raw-input --slurp --sort-keys --arg name "$NAME" "$SECRET" < "$RESOURCES" | "${ENCRYPT[@]}"
} >> "$MANIFEST"

exec -- ./var/nix/bin/tar --create --gzip --file "$OUTPUT/$NAME.tgz" --directory "$DIR" -- helm-wrapper
