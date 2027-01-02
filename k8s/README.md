# README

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
