#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."
umask 077

APP="$1"
SRC="./k8s/apps/$APP"
if [[ -f $SRC.m4.yml ]]; then
  exec -- ./libexec/m4.sh "$SRC.m4.yml" /dev/stdout "$2"
elif [[ -f $SRC/kustomization.yml ]]; then
  exec -- ./var/nix/bin/kustomize build "$SRC"
fi

mkdir -p -- ./var/tmp
TMP="$(mktemp -d ./var/tmp/chart.XXXXXXXX)"
trap 'rm -rf -- "$TMP"' EXIT

cp -- "$SRC/Chart.yml" "$TMP/Chart.yaml"
if [[ -d $SRC/templates ]]; then
  cp -R -- "$SRC/templates" "$TMP/"
fi
if [[ -f $SRC/values.m4.yml ]]; then
  ./libexec/m4.sh "$SRC/values.m4.yml" "$TMP/values.yaml" "$2"
elif [[ -f $SRC/values.yml ]]; then
  cp -- "$SRC/values.yml" "$TMP/values.yaml"
fi

./var/nix/bin/helm dependency build "$TMP" >&2
./var/nix/bin/helm template "$APP" "$TMP" --namespace "$APP" --include-crds
