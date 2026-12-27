include "utils";

def mark_env_secrets:
  (.services[].environment | objects) |=
    with_entries(if .value == null and env[.key] != null then .value = $uuid else . end);

def rewrite_secret_volumes($names):
  (.[] | workload_pod | .volumes[]? | select(.configMap.name | IN($names[]))) |= (
    .secret = (.configMap | .secretName = .name | del(.name))
    | del(.configMap)
  );

def file_secrets:
  def files:
    .[] | select(.kind == "ConfigMap")
    | select(any((.data, .binaryData) | objects | keys[]; contains(".sec.")));

  [files | .metadata.name] as $names
  | files |= (
      .kind = "Secret"
      | .stringData = (.data // {})
      | .data = (.binaryData // {})
      | del(.binaryData)
    )
  | rewrite_secret_volumes($names);

def inherit_env:
  (.initContainers[]? | select(.env == null)).env = (.containers[0].env // []);

def env_secrets:
  def placeholders:
    .[] | pod_spec | containers | .env[]? | select(.value == $uuid);

  ([placeholders | {key: .name, value: env[.name]}] | from_entries) as $data
  | placeholders |= {name, valueFrom: {secretKeyRef: {name: $namespace, key: .name}}}
  | . + [$data | select(length > 0) | {
      apiVersion: "v1",
      kind: "Secret",
      metadata: {name: $namespace, namespace: $namespace},
      stringData: .
    }];

def secrets:
  file_secrets
  | (.[] | workload_pod) |= inherit_env
  | env_secrets;
