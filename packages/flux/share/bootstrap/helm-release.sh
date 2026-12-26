#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

NAMESPACE="$1"
RELEASE="$2"
shift -- 2

BOOTSTRAP="$(dirname -- "$0")"
CHART="$(tar --create --sort=name --gzip --file=- --directory="$BOOTSTRAP/helm" . | base64 --wrap=0)"

ARGS=(--argjson count "$#")
INDEX=0
for FILE in "$@"; do
  ARGS+=(--rawfile "$((INDEX++))" "$FILE")
done

IFS= read -r -d '' -- JQ << 'JQ' || true
($release + "-secrets") as $secret |
([$ARGS.named[range($count) | tostring]] | join("\n---\n")) as $public |

if length > 0 then
  "---",
  {
    apiVersion: "v1",
    kind: "Secret",
    metadata: {namespace: $namespace, name: $secret},
    data: {"secrets.yaml": ({secrets: .} | tojson | @base64)}
  }
else
  empty
end,
  "---",
  {
    apiVersion: "helm.cattle.io/v1",
    kind: "HelmChart",
    metadata: {namespace: $namespace, name: $release},
    spec: {
      chartContent: $chart,
      targetNamespace: $namespace,
      failurePolicy: "abort",
      valuesSecrets: [select(length > 0) | {name: $secret, keys: ["secrets.yaml"]}],
      valuesContent: ({public: $public} | tojson)
    }
  }
JQ

exec -- jq -e --raw-input --slurp --raw-output --arg namespace "$NAMESPACE" --arg release "$RELEASE" --arg chart "$CHART" "${ARGS[@]}" "$JQ"
