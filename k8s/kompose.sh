#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

SRC="$1"
DST="$2"
DEFS="$DST/.env"
shift -- 2

if [[ -n ${RECURSION:-} ]]; then
  FILE="$1"
  DIR="${FILE%/*}"
  if [[ -e $DIR/.disabled ]]; then
    exit 0
  fi
  DIRBASE="${DIR##*/}"
  NAMESPACE="komposed-$DIRBASE"
  TMP="$DST/$NAMESPACE"
  YAML="$TMP.yml"
  KEEL="$(< ./k8s/apps/keel/annotations.json)"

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

  FD_INNER=('(' -type f -or -type l ')')
  mkdir -p -- "$TMP"
  RAND_HEX="$(find "$DIR" "${FD_INNER[@]}" -print0 | xargs -0 --no-run-if-empty -- cat -- "./.facts/$SRC.k8s.env" | b3sum --no-names --length 64 --)"
  for F in "$DIR"/*; do
    B="$TMP/${F##*/}"
    case "$F" in
    *.m4*)
      ./libexec/m4.sh "$F" "${B//'.m4'/''}" "$DEFS" -D"SEC_RAND_HEX=$RAND_HEX"
      ;;
    *)
      cp -fR --dereference -- "$F" "$B"
      ;;
    esac
  done

  printf -- '%s\n' "@ $NAMESPACE" >&2
  HASHED="$(find "$TMP" "${FD_INNER[@]}" -exec cat -- '{}' + | b3sum --no-names --length 32 --)"
  FILE_IN="$TMP/docker-compose.yml"
  YQ=(gojq --yaml-input --yaml-output)
  CONV=(
    ./var/nix/share/sh/zsh/dev/bin/denv.py
    -- "$TMP/.env"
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
  } > "$YAML"
else

  MACHINE='k8s'
  COMPOSE="./k8s/$SRC"

  if (($#)); then
    FILES=()
    for NS in "$@"; do
      for F in "$COMPOSE/$NS"/docker-compose.{yml,m4.yml}; do
        if [[ -s $F ]]; then
          FILES+=("$F")
        fi
      done
    done
  else
    FILES=("$COMPOSE"/*/docker-compose.{yml,m4.yml})
  fi

  make k8s

  ./libexec/facts.sh "$MACHINE" "./.facts/$SRC.k8s".{json,env} > "$DEFS"

  printf -- '%s\n' ">>> $COMPOSE" >&2
  printf -- '%s\0' "${FILES[@]}" | RECURSION=1 xargs -r -0 -I % -P 0 -- "$0" "$SRC" "$DST" %
  printf -- '%s\n' "<<< $DST" >&2
fi
