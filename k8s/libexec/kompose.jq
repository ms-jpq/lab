def read_pod_template: .spec | .template // .jobTemplate.spec.template;

def read_containers: .containers[]?, .initContainers[]?;

def read_placeholders:
  .[] | read_pod_template | .spec | read_containers | .env[]? | select(.value == $uuid);

def read_workload_kind:
  .kind | IN("DaemonSet", "Deployment", "StatefulSet", "CronJob");

def read_secret_ref($key):
  {name: $key, valueFrom: {secretKeyRef: {name: $namespace, key: $key}}};

def read_secret:
  select(length > 0)
  | {
      apiVersion: "v1",
      kind: "Secret",
      metadata: {name: $namespace, namespace: $namespace},
      stringData: .
    };

def update_rollout: (read_pod_template).metadata.annotations."jq.hash" = $hash;

def update_secrets:
  reduce path(read_placeholders) as $path ({resources: ., data: {}};
    (.resources | getpath($path).name) as $key
    | .data[$key] = env[$key]
    | .resources |= setpath($path; read_secret_ref($key))
    | .resources[$path[0]] |= update_rollout
  )
  | .resources + [.data | read_secret];

def update_service:
  .spec.ipFamilyPolicy //= "PreferDualStack"
  | .spec.ipFamilies //= ["IPv6", "IPv4"];

def update_mixin($other):
  if . == null then
    $other
  elif $other == null then
    .
  elif type == "object" and ($other | type) == "object" then
    reduce($other | keys[]) as $k (.; .[$k] |= update_mixin($other[$k]))
  elif type == "array" and ($other | type) == "array" then
    [range([length, ($other | length)] | max) as $i | .[$i] | update_mixin($other[$i])]
  else
    $other
  end;

def update_pod_spec($override):
  .enableServiceLinks //= false
  | .initContainers[]?.env ?= (.containers[].env // [])
  | (read_containers).resources.requests.memory //= "1Mi"
  | if $override then update_mixin($override | fromjson) else . end
  | (read_containers).imagePullPolicy = "Always";

def update_workload:
  .metadata.annotations += $keel
  | if any((read_pod_template).spec.volumes[]?; .configMap) then update_rollout else . end
  | .metadata.annotations."jq.mixin" as $override
  | (read_pod_template).spec |= update_pod_spec($override);

update_secrets
| sort_by(.kind != "Namespace")[]
| if .kind == "Service" then update_service
  elif read_workload_kind then update_workload
  else .
  end
