# README

## Cluster Release Model

| Revision | Managed by                        | Contents                       |
| -------- | --------------------------------- | ------------------------------ |
| 1        | Local `helm install`              | Bucket, credentials            |
| 2+       | Flux `Kustomization(HelmRelease)` | Covering revision 1, workloads |

---

## Bucket Structure

```tree
s3://<bucket>/<cluster>/
├── helm-wrapper.tgz
│   └── helm-wrapper/
│       ├── Chart.yaml
│       ├── crds/
│       │   └── <shard>.yaml
│       └── templates/
│           └── resources.tpl
└── manifests/
    ├── namespaces.yaml
    └── root.yaml
```
