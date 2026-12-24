(.["x-networkpolicy"] // [])[]
| {
    apiVersion: "networking.k8s.io/v1",
    kind: "NetworkPolicy",
    metadata: {
      name: ("addn-policy-" + .),
      namespace: $namespace
    },
    spec: {
      ingress: [
        {
          from: [
            {
              namespaceSelector: {
                matchLabels: {
                  "kubernetes.io/metadata.name": ("komposed-" + .)
                }
              }
            }
          ]
        }
      ]
    }
  }
