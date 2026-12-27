#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/../.."

CLUSTER="$1"
TMP="$2"
DST="$3"
shift -- 3

: "${K8S_S3_ENDPOINT:?}"

FACTS="$TMP/facts.env"
COMPOSE="$TMP/$CLUSTER"
INFRA="$TMP/k8sinfra"
WRAPPER="$TMP/helm-wrapper"

XARGS=(xargs --null --no-run-if-empty --max-args=1 --max-procs=0 --)
TEMPLATES=(./libexec/render.sh --mode render --pubkey "" --credentials '*/@(.env|*.sec.*)' --facts "$FACTS")
MANIFESTS=(./var/nix/bin/gojq --yaml-input --raw-output 'select(. != null) | .kind + "\t" + tojson')
RELEASE=(./packages/flux/share/bootstrap/helm-release.sh flux-crd "$WRAPPER" flux-system root)
KUSTOMIZE=(./var/nix/bin/kustomize build --load-restrictor LoadRestrictionsNone -- ./k8s/kustomize/root)
ENCRYPT=(./var/nix/bin/sops encrypt --input-type json --output-type yaml --encrypted-regex '^data$' -- /dev/stdin)

export -- HELM_CACHE_HOME="$PWD/var/helm/cache"
export -- HELM_CONFIG_HOME="$PWD/var/helm/config"
export -- HELM_DATA_HOME="$PWD/var/helm/data"

export -- SOPS_AGE_RECIPIENTS
AGE_KEY="$(./var/nix/bin/gpg --batch --quiet --decrypt -- ".encrypted/k8s/$CLUSTER.sops.agekey.asc" | sed -E -n -e '/^AGE-SECRET-KEY-/p')"
SOPS_AGE_RECIPIENTS="$(./var/nix/bin/age-keygen -y <<< "$AGE_KEY")"

mkdir -p -- "$COMPOSE" "$WRAPPER/crds"
{
  ./libexec/read-facts.sh "./.facts/k8s/$CLUSTER.k8s"
  tee -- <<- EOF
ENV_K8S_CLUSTER=$CLUSTER
SEC_FLUX_K8S_S3_BUCKET=${K8S_S3_BUCKET:?}
SEC_FLUX_K8S_S3_ENDPOINT=${K8S_S3_ENDPOINT#https://}
SEC_FLUX_SOPS_AGE_KEY=${AGE_KEY:?}
EOF
} > "$FACTS"

cp -R --dereference -- ./k8sinfra "$INFRA"
"${TEMPLATES[@]}" --src ./k8sinfra --dst "$INFRA"

find "./clusters/$CLUSTER" -mindepth 1 -maxdepth 1 -type d -print0 | "${XARGS[@]}" ./k8s/libexec/compose.sh prep "$CLUSTER" "$TMP"
"${TEMPLATES[@]}" --src "./clusters/$CLUSTER" --dst "$COMPOSE"

SHARDS=()
PIDS=()
shopt -u failglob
for FILE in {"$COMPOSE","$INFRA"}/*/@(docker-compose.yml|kustomization.yaml|Chart.yaml); do
  # shellcheck disable=SC2312
  exec {FD}< <(
    DIR="${FILE%/*}"
    NAME="${DIR##*/}"
    CRDS="$WRAPPER/crds/${#SHARDS[@]}.yaml"

    case "${FILE##*/}" in
    docker-compose.yml)
      RENDER=(env -i PATH="$PATH" ./var/nix/bin/denv -- "$DIR/.env" ./k8s/libexec/compose.sh render "$DIR" "komposed-$NAME")
      ;;
    kustomization.yaml)
      RENDER=(./var/nix/bin/kustomize build "$DIR")
      ;;
    Chart.yaml)
      ./var/nix/bin/helm dependency build "$DIR" >&2
      RENDER=(./var/nix/bin/helm template --include-crds --namespace "$NAME" --values "$DIR/values.yaml" -- "$NAME" "$DIR")
      ;;
    *)
      set -x
      exit 2
      ;;
    esac

    "${RENDER[@]}" | "${MANIFESTS[@]}" | while IFS=$'\t' read -r -- KIND OBJECT; do
      if [[ $KIND == CustomResourceDefinition ]]; then
        printf -- '---\n%s\n' "$OBJECT" >> "$CRDS"
      else
        printf -- '---\n%s\n' "$OBJECT"
      fi
    done
  )
  PIDS+=("$!")
  SHARDS+=("/dev/fd/$FD")
done

ENV_K8S_CLUSTER="$CLUSTER" "${RELEASE[@]}" "${SHARDS[@]:?}" < /dev/null | "${KUSTOMIZE[@]}" | "${MANIFESTS[@]}" | while IFS=$'\t' read -r -- KIND OBJECT; do
  printf -- '%s\n' '---'
  if [[ $KIND == Secret ]]; then
    printf -- '%s\n' "$OBJECT" | "${ENCRYPT[@]}"
  else
    printf -- '%s\n' "$OBJECT"
  fi
done > "$TMP/root.yaml"

for PID in "${PIDS[@]}"; do
  wait "$PID"
done
mkdir -- "$DST/manifests"
mv -- "$WRAPPER" "$DST/"
mv -- "$TMP/root.yaml" "$DST/manifests/root.yaml"
