def pod_spec: (.spec.template // .spec.jobTemplate.spec.template) | objects | .spec;

pod_spec |= (
  .initContainers[]?.imagePullPolicy = "Always"
  | (.containers[]?, .initContainers[]?).resources.requests.memory //= "1Mi"
)
