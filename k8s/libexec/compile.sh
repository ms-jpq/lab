#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."

CLUSTER="$1"
TMP="$2"
DST="$3"
shift -- 3

FACTS="$TMP/facts.env"
XARGS=(xargs --null --no-run-if-empty --max-args=1 --max-procs=0 --)
YQ=(./var/nix/bin/gojq --yaml-input --raw-output)
TEMPLATES=(./libexec/render.sh --mode render --pubkey "" --credentials '*/@(.env|*.sec.*)' --facts "$FACTS")
RELEASE=(./packages/flux/share/bootstrap/helm-release.sh helm-native flux-system root)

export -- HELM_CACHE_HOME="$PWD/var/helm/cache"
export -- HELM_CONFIG_HOME="$PWD/var/helm/config"
export -- HELM_DATA_HOME="$PWD/var/helm/data"

export -- SOPS_AGE_RECIPIENTS
SOPS_AGE_RECIPIENTS="$(./var/nix/bin/gpg --batch --quiet --decrypt -- ".encrypted/k8s/$CLUSTER.sops.agekey.asc" | ./var/nix/bin/age-keygen -y)"

mkdir -- "$TMP/$CLUSTER"
{
  ./libexec/read-facts.sh "./.facts/k8s/$CLUSTER.k8s"
  printf -- 'ENV_K8S_CLUSTER=%s\n' "$CLUSTER"
} > "$FACTS"

cp -R --dereference -- ./k8sinfra "$TMP/k8sinfra"
"${TEMPLATES[@]}" --src ./k8sinfra --dst "$TMP/k8sinfra"

find "./clusters/$CLUSTER" -mindepth 1 -maxdepth 1 -type d -print0 | "${XARGS[@]}" ./k8s/libexec/compose.sh prep "$CLUSTER" "$TMP"
"${TEMPLATES[@]}" --src "./clusters/$CLUSTER" --dst "$TMP/$CLUSTER"

SHARDS=()
PIDS=()
shopt -u failglob
for FILE in "$TMP"/{"$CLUSTER",k8sinfra}/*/@(docker-compose.yml|kustomization.yaml|Chart.yaml); do
  DIR="${FILE%/*}"
  DIR_NAME="${DIR##*/}"
  # shellcheck disable=SC2312
  exec {FD}< <(
    case "${FILE##*/}" in
    docker-compose.yml)
      RENDER=(env -i PATH="$PATH" ./var/nix/bin/denv -- "$DIR/.env" ./k8s/libexec/compose.sh render "$DIR" "komposed-$DIR_NAME")
      ;;
    kustomization.yaml)
      RENDER=(./var/nix/bin/kustomize build "$DIR")
      ;;
    Chart.yaml)
      ./var/nix/bin/helm dependency build "$DIR" >&2
      RENDER=(./var/nix/bin/helm template --include-crds --namespace "$DIR_NAME" --values "$DIR/values.yaml" -- "$DIR_NAME" "$DIR")
      ;;
    *)
      set -x
      exit 2
      ;;
    esac
    "${RENDER[@]}" | "${YQ[@]}" --compact-output 'select(. != null) | "---", .'
  )
  PIDS+=("$!")
  SHARDS+=("/dev/fd/$FD")
done

"${RELEASE[@]}" "${SHARDS[@]:?}" < /dev/null | "${YQ[@]}" '.kind + "\t" + tojson' | while IFS=$'\t' read -r -- KIND OBJECT; do
  printf -- '%s\n' '---'
  if [[ $KIND == Secret ]]; then
    printf -- '%s\n' "$OBJECT" | ./var/nix/bin/sops encrypt --input-type json --output-type yaml --encrypted-regex '^data$' -- /dev/stdin
  else
    printf -- '%s\n' "$OBJECT"
  fi
done > "$TMP/root.yaml"

for PID in "${PIDS[@]}"; do
  wait "$PID"
done
mv -- "$TMP/root.yaml" "$DST/root.yaml"
