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
      gojq
      jq
      kubernetes-helm
      kustomize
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
  mkdir clusters/mein/probe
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

  export GNUPGHOME="$TMPDIR/gnupg"
  mkdir -m 0700 -- "$GNUPGHOME"
  trap 'gpgconf --kill all' EXIT
  gpg --batch --passphrase "" --quick-generate-key fixture default default 1d
  KEY=k8s/mein.sops.agekey.asc
  gpg --batch --encrypt --default-recipient-self --output ".encrypted/$KEY" ${encrypted}/"$KEY"
  K8S_S3_ENDPOINT=https://192.0.2.1:9000 K8S_S3_BUCKET=flux ./k8s/libexec/compile.sh mein "$PWD/work" "$out/mein"

  cp -- ${encrypted}/host host
  chmod 0600 host
  for NAME in flux-install.yml flux-init.yml; do
    age --decrypt -i host ${flux}/etc/local/credentials/"$NAME.age" > "$out/$NAME"
    b3sum --no-names < "$out/$NAME" | cmp - ${flux}/etc/local/credentials/"$NAME.age.hash"
  done
  helm template root ${flux}/share/flux/helm-wrapper --namespace flux-system --set-file "secrets.init=$out/flux-init.yml" |
    gojq --yaml-input --slurp -e 'map(.kind + "/" + .metadata.name) | sort == ["Bucket/mein","Kustomization/mein","Secret/flux-s3","Secret/sops-age"]'
  gojq --yaml-input --slurp -e '
    map(select(.kind == "Secret")) as $shards |
    map(select(.kind == "HelmRelease")) as $releases |
    ($releases | length == 1) and
    ($releases[0].spec.valuesFrom | map(.name)) == ($shards | map(.metadata.name)) and
    ($shards | length == 2 and all(.data["secrets.yaml"] | startswith("ENC[")))
  ' "$out/mein/manifests/root.yaml"
''
