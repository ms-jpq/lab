def read_network_policy:
  {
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
  };

(.["x-networkpolicy"][]? | read_network_policy),
.["x-k8s"][]?
