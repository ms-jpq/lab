include "utils";

def container_defaults:
  .resources.requests.memory //= "1Mi"
  | (.securityContext.runAsNonRoot | select(. == null)) = true
  | (.securityContext.allowPrivilegeEscalation | select(. == null)) = false
  | .securityContext.capabilities.drop //= ["ALL"];

def readiness:
  [.ports[]? | select((.protocol // "TCP") == "TCP") | .containerPort] as $tcp
  | if ($tcp | length) == 1 and .readinessProbe == null
    then .readinessProbe.tcpSocket.port = $tcp[0]
    else .
    end;

def defaults:
  (workload_pod | .initContainers[]?).imagePullPolicy = "Always"
  | (workload_pod | containers) |= container_defaults
  | (service_pod | .containers[]?) |= readiness;
