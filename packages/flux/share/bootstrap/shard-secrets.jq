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

def helm_chart($filename):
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

"secrets.yaml" as $filename
| manifests
| shards
| ((.[] | secret($filename)), helm_chart($filename))
| "---", .
