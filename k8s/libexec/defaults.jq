def defaults:
  .initContainers[]?.imagePullPolicy = "Always"
  | (.containers[]?, .initContainers[]?).resources.requests.memory //= "1Mi";
