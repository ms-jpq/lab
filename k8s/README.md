# README

## Cluster Release Model

| Release     | Revision | Namespace     | Managed by           | Contents                                                                   |
| ----------- | -------- | ------------- | -------------------- | -------------------------------------------------------------------------- |
| `bootstrap` | 1        | `kube-system` | K3s: `HelmChart`     | Flux controllers and CRDs                                                  |
| `root`      | 1        | `flux-system` | Local `helm install` | Flux Bucket, Kustomization, bucket credentials and SOPS age key            |
| `root`      | 2+       | `flux-system` | Flux: `HelmRelease`  | Everything in revision 1 plus all rendered infrastructure and applications |

---

## `HelmRelease` Bucket Structure

```tree
s3://<bucket>/<cluster>/
├── helm-wrapper/
│   ├── Chart.yaml
│   ├── crds/
│   │   └── <shard>.yaml
│   └── templates/
│       └── resources.tpl
└── manifests/
    └── root.yaml
```
