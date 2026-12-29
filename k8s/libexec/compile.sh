#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

cd -- "${0%/*}/../.."

CLUSTER="$1"
TMP="$2"
DST="$3"
shift -- 3

: "${K8S_S3_ENDPOINT:?}"
: "${K8S_S3_BUCKET:?}"

FACTS="$TMP/facts.env"
WORK="$TMP/render"
WRAPPER="$TMP/helm-wrapper"

export -- HELM_CACHE_HOME="$PWD/var/helm/cache"
export -- HELM_CONFIG_HOME="$PWD/var/helm/config"
export -- HELM_DATA_HOME="$PWD/var/helm/data"

XARGS=(xargs --null --no-run-if-empty)
RSYNC=(env -C "$WORK" -- "$PWD/var/nix/bin/rsync" --recursive --copy-links --perms --ignore-times --)
MANIFESTS=(./var/nix/bin/gojq --yaml-input --raw-output 'select(. != null) | .kind + "\t" + tojson')

RELEASE=(
  ./var/nix/bin/jq -e --raw-input --slurp --raw-output
  --arg bucket "$CLUSTER" --arg namespace flux-system --arg release root
  --from-file ./k8s/libexec/shard-secrets.jq
)
KUSTOMIZE=(./var/nix/bin/kustomize build --load-restrictor LoadRestrictionsNone -- ./k8s/kustomize/root)
ENCRYPT=(./var/nix/bin/sops encrypt --input-type json --output-type yaml --encrypted-regex '^data$' -- /dev/stdin)

AGE_KEY="$(./var/nix/bin/gpg --batch --quiet --decrypt -- ".encrypted/k8s/$CLUSTER.sops.agekey.asc" | sed -E -n -e '/^AGE-SECRET-KEY-/p')"
export -- SOPS_AGE_RECIPIENTS
SOPS_AGE_RECIPIENTS="$(./var/nix/bin/age-keygen -y <<< "$AGE_KEY")"

{
  ./libexec/read-facts.sh "./.facts/k8s/$CLUSTER.k8s"
  tee -- <<- EOF
ENV_K8S_CLUSTER=$CLUSTER
SEC_FLUX_K8S_S3_BUCKET=$K8S_S3_BUCKET
SEC_FLUX_K8S_S3_ENDPOINT=${K8S_S3_ENDPOINT#https://}
SEC_FLUX_SOPS_AGE_KEY=${AGE_KEY:?}
EOF
} > "$FACTS"

mkdir -p -- "$WORK" "$WRAPPER/crds"
cp -R -- ./packages/flux/share/flux/helm-wrapper/{Chart.yaml,templates} "$WRAPPER/"
"${RSYNC[@]}" "$PWD/k8sinfra/" .
"${RSYNC[@]}" "$PWD/clusters/$CLUSTER/" .
find "$WORK" -mindepth 2 -maxdepth 2 -name .disabled -printf '%h\0' | "${XARGS[@]}" -- rm -rf --
find "$WORK" -mindepth 1 -maxdepth 1 -type d -print0 | "${XARGS[@]}" --max-args=1 --max-procs=0 -- ./k8s/libexec/compose.sh prep "$CLUSTER"
./libexec/render.sh --mode render --src . --dst "$WORK" --pubkey "" --credentials '*/@(.env|*.sec.*)' --facts "$FACTS"

SHARDS=()
PIDS=()
for FILE in "$WORK"/*/@(docker-compose.yml|kustomization.yaml|Chart.yaml); do
  # shellcheck disable=SC2312
  exec {FD}< <(
    CRDS="$WRAPPER/crds/${#SHARDS[@]}.yaml"
    DIR="${FILE%/*}"
    NAME="${DIR##*/}"

    case "${FILE##*/}" in
    docker-compose.yml)
      exec -- env -i PATH="$PATH" ./var/nix/bin/denv -- "$DIR/.env" ./k8s/libexec/compose.sh render "$DIR" "komposed-$NAME"
      ;;
    kustomization.yaml)
      exec -- ./var/nix/bin/kustomize build -- "$DIR"
      ;;
    Chart.yaml)
      ./var/nix/bin/helm dependency build -- "$DIR" >&2
      VALUES=("$DIR"/values?(.sec).yaml)
      exec -- ./var/nix/bin/helm template --include-crds --namespace "$NAME" "${VALUES[@]/#/--values=}" -- "$NAME" "$DIR"
      ;;
    *)
      set -x
      exit 2
      ;;
    esac | "${MANIFESTS[@]}" | while IFS=$'\t' read -r -- KIND OBJECT; do
      if [[ $KIND == CustomResourceDefinition ]]; then
        printf -- '---\n%s\n' "$OBJECT" >> "$CRDS"
      else
        printf -- '---\n%s\n' "$OBJECT"
      fi
    done
    printf -- '\0'
  )
  PIDS+=("$!")
  SHARDS+=("/dev/fd/$FD")
done

"${RELEASE[@]}" "${SHARDS[@]:?}" | "${KUSTOMIZE[@]}" | "${MANIFESTS[@]}" | while IFS=$'\t' read -r -- KIND OBJECT; do
  printf -- '%s\n' '---'
  if [[ $KIND == Secret ]]; then
    "${ENCRYPT[@]}" <<< "$OBJECT"
  else
    printf -- '%s\n' "$OBJECT"
  fi
done > "$TMP/root.yaml"

for PID in "${PIDS[@]}"; do
  wait "$PID"
done
mkdir -p -- "$DST/manifests"
./var/nix/bin/helm package --destination "$WRAPPER" -- "$WRAPPER" >&2
mv -f -- "$WRAPPER"/*.tgz "$DST/helm-wrapper.tgz"
exec -- mv -f -- "$TMP/root.yaml" "$DST/manifests/root.yaml"
