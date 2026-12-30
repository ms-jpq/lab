include "utils";

def container_defaults:
  .resources.requests.memory //= "1Mi"
  | (.securityContext.allowPrivilegeEscalation | select(. == null)) = false;

def readiness:
  [.ports[]? | select((.protocol // "TCP") == "TCP") | .containerPort] as $tcp
  | if ($tcp | length) == 1 and .readinessProbe == null
    then .readinessProbe.tcpSocket.port = $tcp[0]
    else .
    end;

def k8up_annotations:
  (.metadata.annotations // {} | with_entries(select(.key | startswith("k8up.io/")))) as $annotations
  | if $annotations != {} then
      ((.spec.template, .spec.jobTemplate.spec.template) | objects | .metadata.annotations) |= ($annotations + .)
    else
      .
    end;

def defaults:
  (workload_pod | containers) |= container_defaults
  | k8up_annotations
  | (service_pod | .containers[]?) |= readiness;
