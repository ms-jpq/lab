# README

## Cluster Release Model

| Helm release | Revision | Release namespace | Contents                                                                   |
| ------------ | -------- | ----------------- | -------------------------------------------------------------------------- |
| `bootstrap`  | 1        | `kube-system`     | Flux controllers and CRDs                                                  |
| `root`       | 1        | `flux-system`     | Flux Bucket, bucket credentials and SOPS age key                           |
| `root`       | 2+       | `flux-system`     | Everything in revision 1 plus all rendered infrastructure and applications |
