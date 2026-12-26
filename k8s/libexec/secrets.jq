def pod_spec: (.spec.template // .spec.jobTemplate.spec.template).spec;

def workload_pods:
  .[] | select(.kind | IN("CronJob", "DaemonSet", "Deployment", "Job", "ReplicaSet", "ReplicationController", "StatefulSet"))
  | pod_spec;

def secret_files:
  .[] | select(.kind == "ConfigMap")
  | select(any((.data, .binaryData) | objects | keys[]; contains(".sec.")));

def placeholders:
  .[] | pod_spec | (.containers[]?, .initContainers[]?) | .env[]? | select(.value == $uuid);

[secret_files | .metadata.name] as $files
| secret_files |= (
    .kind = "Secret"
    | .data = ((.data // {} | map_values(@base64)) + (.binaryData // {}))
    | del(.binaryData)
  )
| workload_pods |= (
    (.initContainers[]? | select(.env == null)).env = (.containers[0].env // [])
    | (.volumes[]? | select(.configMap.name | IN($files[]))) |= (
        .secret = (.configMap | .secretName = .name | del(.name))
        | del(.configMap)
      )
  )
| ([placeholders | {key: .name, value: env[.name]}] | from_entries) as $data
| placeholders |= {name, valueFrom: {secretKeyRef: {name: $namespace, key: .name}}}
| .[], ($data | select(length > 0) | {
    apiVersion: "v1",
    kind: "Secret",
    metadata: {name: $namespace, namespace: $namespace},
    stringData: .
  })
