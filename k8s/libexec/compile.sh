#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."

CLUSTER="$1"
TMP="$2"
shift -- 2

FACTS="$TMP/facts.env"
WORK="$TMP/render"

RSYNC=(env -C "$WORK" -- "$PWD/var/nix/bin/rsync" --recursive --copy-links --perms --ignore-times --)

WORKERS=(xargs --null --no-run-if-empty --max-args=1 --max-procs=0 -- ./k8s/libexec/release.sh "$CLUSTER" "$TMP")

umask 077
mkdir -p -- "$WORK" "$TMP/pending/manifests" "$TMP/common" "$TMP/compose"
for STAGE in common compose; do
  cp -- "./k8s/$STAGE.kustomization.yaml" "$TMP/$STAGE/kustomization.yaml"
done

AGE_KEY="$(./var/nix/bin/sq --batch --quiet decrypt -- "./.facts/k8s/$CLUSTER.sops.agekey.asc" | sed -E -n -e '/^AGE-SECRET-KEY-/p')"
export -- SOPS_AGE_RECIPIENTS
SOPS_AGE_RECIPIENTS="$(./var/nix/bin/age-keygen -y <<< "$AGE_KEY")"

{
  ./libexec/read-facts.sh "./.facts/k8s/"
  ./libexec/read-facts.sh "./.facts/k8s/$CLUSTER.k8s"
  printf -- 'ENV_K8S_CLUSTER=%s\nSEC_FLUX_SOPS_AGE_KEY=%s\n' "$CLUSTER" "${AGE_KEY:?}"
} > "$FACTS"

"${RSYNC[@]}" "$PWD/k8sinfra/" .
"${RSYNC[@]}" "$PWD/clusters/$CLUSTER/" .
find "$WORK" -mindepth 2 -maxdepth 2 -name .disabled -printf '%h\0' | xargs --null --no-run-if-empty -- rm -rf --
find "$WORK" -mindepth 1 -maxdepth 1 -type d -print0 | "${WORKERS[@]}"
exec -- mv -T -- "$TMP/pending" "$TMP/output"
