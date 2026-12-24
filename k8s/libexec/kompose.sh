#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CLUSTER="$1"
TMP="$2"
DST="$3"
shift -- 3

if (($# == 0)); then
  find "$TMP/$CLUSTER" -mindepth 2 -maxdepth 2 -name docker-compose.yml -print0 | xargs --null --no-run-if-empty --max-args=1 --max-procs=0 -- "$0" "$CLUSTER" "$TMP" "$DST"
  exit 0
fi

FILE_IN="$1"
DIR="${FILE_IN%/*}"
NAMESPACE="komposed-${DIR##*/}"
KEEL="$(< "$TMP/apps/keel/annotations.json")"

read -r -d '' -- JQ <<- 'JQ' || true
def mixin($other):
  if . == null then
    $other
  elif $other == null then
    .
  elif type == "object" and ($other | type) == "object" then
    reduce($other | keys[]) as $k (.; .[$k] |= mixin($other[$k]))
  elif type == "array" and ($other | type) == "array" then
    [range([length, ($other | length)] | max) as $i | .[$i] | mixin($other[$i])]
  else
    $other
  end;

def lens: .spec | .template // .jobTemplate.spec.template;

sort_by(.kind != "Namespace")[]
| if .kind == "Service" then
    .spec.ipFamilyPolicy //= "PreferDualStack"
    | .spec.ipFamilies //= ["IPv6", "IPv4"]
  else
    .
  end
| (.kind | IN(["DaemonSet", "Deployment", "StatefulSet", "CronJob"][])) as $pods
| if $pods | not then
    .
  else
    .metadata.annotations += $keel
    | (. | lens).spec.enableServiceLinks //= false
    | (. | lens).spec.initContainers?.[]?.env ?= ((. | lens).spec.containers[].env // [])
    | (. | lens).spec.containers |= map(.resources.requests.memory //= "1Mi")
    | if ((. | lens).spec.initContainers // []) | length > 0 then
        (. | lens).spec.initContainers |= map(.resources.requests.memory //= "1Mi")
      else
        .
      end
    | if ([((. | lens).spec.volumes // [])[].configMap // empty] | length) > 0 then
        (. | lens).metadata.annotations."jq.hash" = $hash
      else
        .
      end
    | if .metadata.annotations."jq.mixin" then
        . as $this
        | ($this | lens).spec |= mixin($this.metadata.annotations."jq.mixin" | fromjson)
      else
        .
      end
    | ((. | lens).spec | .containers[], .initContainers[]?).imagePullPolicy = "Always"
  end
JQ

read -r -d '' -- JQ_NETPOL <<- 'JQ' || true
(.["x-networkpolicy"] // [])[]
| {
    apiVersion: "networking.k8s.io/v1",
    kind: "NetworkPolicy",
    metadata: {
      name: ("addn-policy-" + .),
      namespace: "${COMPOSE_PROJECT_NAME}"
    },
    spec: {
      ingress: [
        {
          from: [
            {
              namespaceSelector: {
                matchLabels: {
                  "kubernetes.io/metadata.name": ("komposed-" + .)
                }
              }
            }
          ]
        }
      ]
    }
  }
JQ

printf -- '%s\n' "@ $NAMESPACE" >&2
HASHED="$(find "$DIR" -type f -exec cat -- '{}' + | b3sum --no-names --length 32 --)"
YQ=(gojq --yaml-input --yaml-output)
CONV=(
  ./var/nix/share/sh/zsh/dev/bin/denv.py
  -- "$DIR/.env"
  ./var/nix/bin/kompose convert
  --stdout
  --with-kompose-annotation=false
  --generate-network-policies
  --service-group-mode label
  --namespace "$NAMESPACE"
  --file "$FILE_IN"
)
{
  printf -- '%s\n' '---'
  "${CONV[@]}" | "${YQ[@]}" --slurp --arg namespace "$NAMESPACE" --argjson keel "$KEEL" --arg hash "$HASHED" "$JQ"
  cat -- ./k8s/networkpolicy.k8s.yml | K8S_NAMESPACE="$NAMESPACE" envsubst
  printf -- '%s\n' '---'
  "${YQ[@]}" "$JQ_NETPOL" < "$FILE_IN" | COMPOSE_PROJECT_NAME="$NAMESPACE" envsubst
  printf -- '%s\n' '---'
  "${YQ[@]}" '(.["x-k8s"] // [])[]' < "$FILE_IN" | COMPOSE_PROJECT_NAME="$NAMESPACE" envsubst
} > "$DST/$NAMESPACE.yml"
