def container_defaults:
  .resources.requests.memory //= "1Mi"
  | (.securityContext.allowPrivilegeEscalation | select(. == null)) = false;

def defaults:
  .initContainers[]?.imagePullPolicy = "Always"
  | (.containers[]?, .initContainers[]?) |= container_defaults;
