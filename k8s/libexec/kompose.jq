def util_mixin($other):
  if $other == null then
    .
  elif type == "object" and ($other | type) == "object" then
    reduce($other | keys[]) as $k (.; .[$k] |= util_mixin($other[$k]))
  elif type == "array" and ($other | type) == "array" then
    [range([length, ($other | length)] | max) as $i | .[$i] | util_mixin($other[$i])]
  else
    $other
  end;

def is_workload:
  .kind | IN("DaemonSet", "Deployment", "StatefulSet", "CronJob");

def lens_pod_template: .spec | .template // .jobTemplate.spec.template;

def lens_containers: .containers[]?, .initContainers[]?;

def lens_placeholders:
  .[] | lens_pod_template | .spec | lens_containers | .env[]? | select(.value == $uuid);

def derive_secret_files:
  [
    .[]
    | select(.kind == "ConfigMap")
    | select(any((.data, .binaryData) | objects | keys[]; startswith(".")))
    | .metadata.name
  ];

def derive_env_ref($key):
  {name: $key, valueFrom: {secretKeyRef: {name: $namespace, key: $key}}};

def derive_env_secret:
  select(length > 0)
  | {
      apiVersion: "v1",
      kind: "Secret",
      metadata: {name: $namespace, namespace: $namespace},
      stringData: .
    };

def update_rollout_hash($has_env_secret):
  if $has_env_secret or any(.spec.volumes[]?; .configMap or .secret) then
    .metadata.annotations."jq.hash" = $hash
  else
    .
  end;

def update_secret_file:
  .kind = "Secret"
  | .data = ((.data // {} | map_values(@base64)) + (.binaryData // {}))
  | del(.binaryData);

def update_secret_volume:
  .secret = (.configMap | .secretName = .name | del(.name))
  | del(.configMap);

def update_env_secrets:
  reduce path(lens_placeholders) as $path ({resources: ., data: {}, rollout: []};
    (.resources | getpath($path).name) as $key
    | .data[$key] = env[$key]
    | .resources |= setpath($path; derive_env_ref($key))
    | .rollout[$path[0]] = true
  );

def update_service:
  .spec.ipFamilyPolicy //= "PreferDualStack"
  | .spec.ipFamilies //= ["IPv6", "IPv4"];

def update_pod_spec($files; $override):
  .enableServiceLinks //= false
  | (.volumes[]? | select(.configMap.name | IN($files[]))) |= update_secret_volume
  | .initContainers[]?.env ?= (.containers[].env // [])
  | (lens_containers).resources.requests.memory //= "1Mi"
  | if $override then util_mixin($override | fromjson) else . end
  | (lens_containers).imagePullPolicy = "Always";

def kustomize_mixin($files; $has_env_secret):
  .metadata.annotations += $keel
  | .metadata.annotations."jq.mixin" as $override
  | lens_pod_template |= (
      update_rollout_hash($has_env_secret)
      | .spec |= update_pod_spec($files; $override)
    );

def update_resource($files; $has_env_secret):
  if .kind == "Service" then update_service
  elif .kind == "ConfigMap" and (.metadata.name | IN($files[])) then update_secret_file
  elif is_workload then kustomize_mixin($files; $has_env_secret)
  else .
  end;

derive_secret_files as $files
| sort_by(.kind != "Namespace")
| update_env_secrets
| .rollout as $rollout
| (.resources | range(length) as $i | .[$i] | update_resource($files; $rollout[$i])),
  (.data | derive_env_secret)
