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

def helm_release($filename):
  {
    apiVersion: "helm.toolkit.fluxcd.io/v2",
    kind: "HelmRelease",
    metadata: {namespace: $namespace, name: $release},
    spec: {
      chart: {
        spec: {
          chart: "./\($bucket)/helm-wrapper.tgz",
          sourceRef: {kind: "Bucket", name: $bucket}
        }
      },
      valuesFrom: map({kind: "Secret", name: .name, valuesKey: $filename})
    }
  };

"secrets.yaml" as $filename
| split("\u0000")
| map(select(length > 0))
| shards
| (.[] | secret($filename)), helm_release($filename)
| "---", .
