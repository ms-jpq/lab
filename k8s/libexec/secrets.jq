include "defaults";

def pod_spec: (.spec.template // .spec.jobTemplate.spec.template).spec;

def workload_pod:
  select(.kind | IN("CronJob", "DaemonSet", "Deployment", "Job", "ReplicaSet", "ReplicationController", "StatefulSet"))
  | pod_spec;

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
    .[] | pod_spec | (.containers[]?, .initContainers[]?) | .env[]? | select(.value == $uuid);

  ([placeholders | {key: .name, value: env[.name]}] | from_entries) as $data
  | placeholders |= {name, valueFrom: {secretKeyRef: {name: $namespace, key: .name}}}
  | .[], ($data | select(length > 0) | {
      apiVersion: "v1",
      kind: "Secret",
      metadata: {name: $namespace, namespace: $namespace},
      stringData: .
    });

file_secrets
| (.[] | workload_pod) |= inherit_env
| env_secrets
| workload_pod |= defaults
