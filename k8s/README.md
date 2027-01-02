# Kubernetes releases

## Generation pipeline

```text
docker-compose.yml
  ↓ jq preprocess
  ↓ Kompose
  ↓ compose.kustomization.yaml
  ↓ jq postprocess
  ↓ common.kustomization.yaml
  ↓ <release>/kustomization.yaml
  ↓ package
```

---

## Bucket Structure

```tree
s3://<bucket>/<cluster>/
├── <release>.tgz
│   └── helm-wrapper/
│       ├── Chart.yaml
│       ├── crds/
│       │   └── bundle.yaml
│       └── templates/
│           └── resources.tpl
└── manifests/
    └── <release>.yaml
```
