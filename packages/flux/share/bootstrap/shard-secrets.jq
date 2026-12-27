def manifests:
  [range($count) | $ARGS.named[tostring] | select(length > 0)];

def padded_index($width):
  tostring | "0" * ($width - length) + .;

def shards:
  (length | tostring | length) as $width
  | to_entries
  | map(
      (.key | padded_index($width)) as $index
      | {
          name: "\($release)-shard-\($index)",
          values: {secrets: {($index): .value}}
        }
    );

def secret($filename):
  {
    apiVersion: "v1",
    kind: "Secret",
    metadata: {namespace: $namespace, name: .name},
    data: {($filename): (.values | tojson | @base64)}
  };

def helm_chart($filename; $chart):
  {
    apiVersion: "helm.cattle.io/v1",
    kind: "HelmChart",
    metadata: {namespace: $namespace, name: $release},
    spec: {
      chartContent: $chart,
      targetNamespace: $namespace,
      failurePolicy: "abort",
      valuesSecrets: map({name: .name, keys: [$filename]})
    }
  };

def helm_release($filename; $bucket):
  {
    apiVersion: "helm.toolkit.fluxcd.io/v2",
    kind: "HelmRelease",
    metadata: {namespace: $namespace, name: $release},
    spec: {
      chart: {
        spec: {
          chart: "./\($bucket)/helm-wrapper",
          sourceRef: {kind: "Bucket", name: $bucket}
        }
      },
      valuesFrom: map({kind: "Secret", name: .name, valuesKey: $filename})
    }
  };

"secrets.yaml" as $filename
| manifests
| shards
| (.[] | secret($filename)),
  (if $action == "helm-native" then helm_chart($filename; $source) else helm_release($filename; $source) end)
| "---", .
