#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

NAMESPACE="$1"
RELEASE="$2"
shift -- 2

BOOTSTRAP="${0%/*}"
CHART="$(tar --create --sort=name --gzip --file=- --directory="$BOOTSTRAP" helm | base64 --wrap=0)"

IFS= read -r -d '' -- JQ << 'JQ' || true
($release + "-values") as $secret |
"---",
{
  apiVersion: "v1",
  kind: "Secret",
  metadata: {namespace: $namespace, name: $secret},
  data: {"values.yaml": ({resources: .} | tojson | @base64)}
},
"---",
{
  apiVersion: "helm.cattle.io/v1",
  kind: "HelmChart",
  metadata: {namespace: $namespace, name: $release},
  spec: {
    chartContent: $chart,
    targetNamespace: $namespace,
    failurePolicy: "abort",
    valuesSecrets: [{name: $secret, keys: ["values.yaml"]}]
  }
}
JQ

exec -- jq -e --raw-input --slurp --raw-output --arg namespace "$NAMESPACE" --arg release "$RELEASE" --arg chart "$CHART" "$JQ"
