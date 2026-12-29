include "utils";

def container_defaults:
  .resources.requests.memory //= "1Mi"
  | (.securityContext.runAsNonRoot | select(. == null)) = (.securityContext.runAsUser != 0)
  | (.securityContext.allowPrivilegeEscalation | select(. == null)) = false;

def readiness:
  [.ports[]? | select((.protocol // "TCP") == "TCP") | .containerPort] as $tcp
  | if ($tcp | length) == 1 and .readinessProbe == null
    then .readinessProbe.tcpSocket.port = $tcp[0]
    else .
    end;

def inherit_identity:
  .containers as [$app]
  | (.initContainers[]? | select(.image == $app.image)) |= (
      if .securityContext.runAsUser == null and $app.securityContext.runAsUser != null
      then ($app.securityContext | {runAsUser, runAsGroup} | map_values(select(. != null))) as $identity
        | .securityContext = ($identity + .securityContext)
      else .
      end
    );

def defaults:
  (workload_pod | select(.containers | length == 1)) |= inherit_identity
  | (workload_pod | .initContainers[]?).imagePullPolicy = "Always"
  | (workload_pod | containers) |= container_defaults
  | (service_pod | .containers[]?) |= readiness;
