{
  pkgs,
  fixturePackage,
  setupOpenPGP,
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
      gettext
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
      sequoia-sq
      sops
    ];
  };
  src = pkgs.lib.fileset.toSource {
    root = ../..;
    fileset = pkgs.lib.fileset.unions [
      ../../k8s/libexec
      ../../k8s/common.kustomization.yaml
      ../../k8s/compose.kustomization.yaml
      ../../k8s/helm-release.k8s.yml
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

  mkdir -p -- "$out" var .facts/k8s clusters/mein work
  cp -R -- ${src}/. .
  chmod -R u+w k8sinfra k8s libexec packages
  patchShebangs --build k8s libexec packages
  ln -s -- ${tools} var/nix
  echo SEC_FLUX_K8S_S3_ENDPOINT=https://192.0.2.1:9000 > .facts/k8s/.env
  echo '{"ENV_FLUX_K8S_S3_BUCKET":"flux"}' > .facts/k8s/mein.k8s.json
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

  ${setupOpenPGP}
  KEY=k8s/mein.sops.agekey.asc
  gpg --batch --encrypt --default-recipient-self --output ".facts/$KEY" ${encrypted}/"$KEY"
  ./k8s/libexec/compile.sh mein "$PWD/work"
  mv -- work/output "$out/mein"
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
  find "$out/mein" -type f -printf '%P\n' | sort | cmp - <(printf -- '%s\n' crds.tgz flux-system.tgz manifests/{crds,flux-system,probe}.yaml probe.tgz)
  helm show crds "$out/mein/crds.tgz" |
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
  for CHART in ${flux}/share/flux/helm-wrapper "$out/mein/flux-system.tgz"; do
    helm template flux-system "$CHART" --namespace flux-system --set-file "resources=$out/flux-init.yml" |
      gojq --yaml-input --slurp -e 'map(.kind + "/" + .metadata.name) | sort == ["Bucket/mein","Kustomization/mein","Secret/flux-s3","Secret/sops-age"]'
  done
  for NAME in crds probe flux-system; do
    gojq --yaml-input --slurp -e --arg name "$NAME" '
      (map(.kind) | sort) == ["HelmRelease","Secret"] and
      all(.[]; .metadata.name == $name and .metadata.namespace == "flux-system") and
      any(.[]; .kind == "Secret" and (.data["secrets.yaml"] | startswith("ENC["))) and
      any(.[]; .kind == "HelmRelease" and
        (.metadata.annotations["kustomize.toolkit.fluxcd.io/prune"] == "disabled") == ($name == "flux-system") and
        .spec.healthCheckExprs == null and
        .spec.interval == "1m" and
        .spec.releaseName == null and
        .spec.chart.spec.sourceRef == {kind:"Bucket",name:"mein"} and
        .spec.chart.spec.chart == ("./mein/" + $name + ".tgz") and
        .spec.valuesFrom == [{kind:"Secret",name:$name,valuesKey:"secrets.yaml"}])
    ' "$out/mein/manifests/$NAME.yaml"
  done

  mv clusters/mein/crds/dogs.yaml clusters/mein/crds/missing.yaml
  mkdir failed
  if ./k8s/libexec/compile.sh mein "$PWD/failed" 2>failure.log; then
    exit 1
  fi
  grep -q 'dogs.yaml' failure.log
  test ! -e failed/output
''
