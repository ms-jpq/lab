# README

## Cluster Release Model

| Revision | Managed by           | Contents                                                                   |
| -------- | -------------------- | -------------------------------------------------------------------------- |
| 1        | Local `helm install` | Flux Bucket, Kustomization, bucket credentials and SOPS age key            |
| 2+       | Flux `HelmRelease`   | Everything in revision 1 plus all rendered infrastructure and applications |

---

## `HelmRelease` Bucket Structure

```tree
s3://<bucket>/<cluster>/
├── helm-wrapper.tgz/
│   ├── Chart.yaml
│   ├── crds/
│   │   └── <shard>.yaml
│   └── templates/
│       └── resources.tpl
└── manifests/
    └── root.yaml
```
