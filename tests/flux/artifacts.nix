{
  pkgs,
  fixturePackage,
  encrypted,
  ...
}:
let
  tools = pkgs.buildEnv {
    name = "flux-build-tools";
    paths = with pkgs; [
      age
      b3sum
      bash
      coreutils
      diffutils
      findutils
      gawk
      getopt
      gnum4
      gnupg
      gnused
      gnutar
      gojq
      jq
      kubernetes-helm
      kustomize
      rsync
      sops
    ];
  };
  src = pkgs.lib.fileset.toSource {
    root = ../..;
    fileset = pkgs.lib.fileset.unions [
      ../../k8s/libexec
      ../../k8s/kustomize/root
      ../../k8sinfra/flux-system
      ../../libexec/read-facts.sh
      ../../libexec/render.sh
      ../../packages/unix/lib/libexec/m4
      ../../packages/flux/share
    ];
  };
  flux = (fixturePackage ../../packages/flux).out;
in
pkgs.runCommand "test-flux-artifacts" { nativeBuildInputs = [ tools ]; } ''
  set -Eeuo pipefail
  shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

  mkdir -p -- "$out" var .facts/k8s .encrypted/k8s clusters/mein work
  cp -R -- ${src}/. .
  chmod -R u+w k8sinfra k8s libexec packages
  patchShebangs --build k8s libexec packages
  ln -s -- ${tools} var/nix
  grep '^SEC_FLUX_RO_' ${encrypted}/facts > .facts/k8s/mein.k8s.env
  echo SEC_DOMAIN=example.org >> .facts/k8s/mein.k8s.env
  mkdir k8sinfra/{probe,disabled,disabled-helm} clusters/mein/{probe,crds,disabled,disabled-compose}
  touch k8sinfra/disabled-helm/.disabled clusters/mein/{disabled,disabled-compose}/.disabled
  echo invalid > k8sinfra/disabled/kustomization.yaml
  echo 'helmCharts: [{name: rover}]' > k8sinfra/disabled-helm/kustomization.yaml
  echo invalid > clusters/mein/disabled-compose/docker-compose.yml
  echo shared > k8sinfra/probe/origin
  echo bucket > clusters/mein/probe/origin
  touch -r k8sinfra/probe/origin clusters/mein/probe/origin
  echo inherited > k8sinfra/probe/base
  cat > clusters/mein/probe/kustomization.yaml <<'EOF'
  apiVersion: kustomize.config.k8s.io/v1beta1
  kind: Kustomization
  namespace: flux-system
  generatorOptions:
    disableNameSuffixHash: true
  configMapGenerator:
    - name: bucket-probe
      literals: [origin=bucket]
  EOF
  cat > clusters/mein/crds/kustomization.yaml <<'EOF'
  apiVersion: kustomize.config.k8s.io/v1beta1
  kind: Kustomization
  resources: [dogs.yaml]
  EOF
  cat > clusters/mein/crds/dogs.yaml <<'EOF'
  apiVersion: v1
  kind: Namespace
  metadata:
    name: dogs
    labels:
      owner: rover
  ---
  apiVersion: apiextensions.k8s.io/v1
  kind: CustomResourceDefinition
  metadata:
    name: dogs.example.org
  spec:
    group: example.org
    names: {kind: Dog, plural: dogs}
    scope: Namespaced
    versions:
      - name: v1
        served: true
        storage: true
        schema:
          openAPIV3Schema: {type: object}
  EOF

  export GNUPGHOME="$TMPDIR/gnupg"
  mkdir -m 0700 -- "$GNUPGHOME"
  trap 'gpgconf --kill all' EXIT
  gpg --batch --passphrase "" --quick-generate-key fixture default default 1d
  KEY=k8s/mein.sops.agekey.asc
  gpg --batch --encrypt --default-recipient-self --output ".encrypted/$KEY" ${encrypted}/"$KEY"
  export K8S_S3_ENDPOINT=https://192.0.2.1:9000 K8S_S3_BUCKET=flux
  ./k8s/libexec/compile.sh mein "$PWD/work" "$out/mein"
  for STACK in disabled disabled-helm disabled-compose; do
    test ! -e "work/render/$STACK"
  done
  cmp clusters/mein/probe/origin work/render/probe/origin
  cmp k8sinfra/probe/base work/render/probe/base
  kustomize build work/render/flux-system | gojq --yaml-input --slurp -e '
    any(.[]; .kind == "Ingress" and .metadata.namespace == "flux-system" and
      .spec.ingressClassName == "traefik" and .spec.rules[0].host == "flux.example.org" and
      .spec.rules[0].http.paths[0].backend.service == {name:"flux-operator", port:{number:9080}}) and
    any(.[]; .kind == "NetworkPolicy" and .spec.podSelector.matchLabels["app.kubernetes.io/name"] == "flux-operator" and
      .spec.ingress[0].from[0].namespaceSelector.matchLabels["kubernetes.io/metadata.name"] == "traefik" and
      .spec.ingress[0].ports == [{port:9080}])
  '
  find "$out/mein" -type f -printf '%P\n' | sort | cmp - <(printf -- '%s\n' helm-wrapper.tgz manifests/namespaces.yaml manifests/root.yaml)
  gojq --yaml-input --slurp -e '
    length == 1 and (.[0] | .kind == "Namespace" and .metadata.name == "dogs" and
      .metadata.labels.owner == "rover")
  ' "$out/mein/manifests/namespaces.yaml"
  helm show crds "$out/mein/helm-wrapper.tgz" |
    gojq --yaml-input -e '.kind == "CustomResourceDefinition" and .metadata.name == "dogs.example.org"'

  cp -- ${encrypted}/host host
  chmod 0600 host
  age --decrypt -i host ${flux}/etc/local/credentials/flux-init.yml.age > "$out/flux-init.yml"
  b3sum --no-names < "$out/flux-init.yml" | cmp - ${flux}/etc/local/credentials/flux-init.yml.age.hash
  gojq --yaml-input -e '
    .kind == "FluxInstance" and .metadata.name == "flux" and
    .spec.cluster.networkPolicy == true and
    .spec.cluster.domain == "cluster.home.arpa" and .spec.sync == null and
    (.spec.components | sort) == ["helm-controller","kustomize-controller","source-controller"]
  ' ${flux}/share/flux/instance.yml
  for CHART in ${flux}/share/flux/helm-wrapper "$out/mein/helm-wrapper.tgz"; do
    helm template root "$CHART" --namespace flux-system --set-file "secrets.init=$out/flux-init.yml" |
      gojq --yaml-input --slurp -e 'map(.kind + "/" + .metadata.name) | sort == ["Bucket/mein","Kustomization/mein","Secret/flux-s3","Secret/sops-age"]'
  done
  gojq --yaml-input --slurp -e '
    map(select(.kind == "Secret")) as $shards |
    map(select(.kind == "HelmRelease")) as $releases |
    ($releases | length == 1) and
    ($releases[0] | .metadata.namespace == "flux-system" and .spec.releaseName == "root" and .spec.targetNamespace == "default") and
    ($releases[0].spec.chart.spec | .sourceRef == {kind:"Bucket",name:"mein"} and .chart == "./mein/helm-wrapper.tgz") and
    ($releases[0].spec.valuesFrom | map(.name)) == ($shards | map(.metadata.name)) and
    ($shards | length == 2 and all(.data["secrets.yaml"] | startswith("ENC[")))
  ' "$out/mein/manifests/root.yaml"

  mv clusters/mein/crds/dogs.yaml clusters/mein/crds/missing.yaml
  mkdir failed
  if ./k8s/libexec/compile.sh mein "$PWD/failed" "$PWD/partial" 2>failure.log; then
    exit 1
  fi
  grep -q 'dogs.yaml' failure.log
  test ! -e partial
''
