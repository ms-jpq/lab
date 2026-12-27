{
  pkgs,
  src,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
  renderer = utils.renderer pkgs;
  release = strategy: namespace: name: ''
    {
      TMP="$(mktemp -d)"
      bash ${./share/bootstrap}/helm-release.sh ${strategy} "$TMP" ${namespace} ${name}
    }'';
in
{
  imports = [ ../k3s ];

  passthru.init-flux-sops =
    utils.runCommandInitSecret "k8s/\${1:?}.sops.agekey"
      {
        inherit pkgs vars;
        name = "flux-sops";
        runtimeInputs = [ pkgs.age ];
      }
      ''
        age-keygen
      '';

  out =
    utils.runCommandPost "flux"
      {
        inherit pkgs;
        src = builtins.path {
          path = src;
          filter = path: _: path != "${toString src}/share/bootstrap";
        };
        nativeBuildInputs = with pkgs; [
          fluxcd
          gawk
          gnum4
          gnupg
          jq
          kustomize
        ];
      }
      ''
        flux install --export --cluster-domain cluster.home.arpa --components source-controller,kustomize-controller,helm-controller | ${
          release "helm-native" "kube-system" "bootstrap"
        } | ${vars.shell.ageEncrypt "flux-install.yml"}

        FACTS="$(${vars.shell.decryptFacts})"
        export -- ENV_K8S_CLUSTER
        ENV_K8S_CLUSTER="$(sed -E -n -e 's/^ENV_K8S_CLUSTER=//p' <<< "$FACTS")"
        AGE_KEY="$(${vars.shell.gpgDecrypt} < "${vars.encrypted}/k8s/''$ENV_K8S_CLUSTER.sops.agekey.asc" | sed -E -n -e '/^AGE-SECRET-KEY-/p')"
        M4=(${renderer}/packages/unix/lib/libexec/m4/m4.sh ${./share/bootstrap/etc/local/credentials/init.sec.m4.yml})
        KUSTOMIZE=(kustomize build --load-restrictor LoadRestrictionsNone -- ${../../k8s/kustomize/root})

        printf -- '%s\n' "$FACTS" "SEC_FLUX_SOPS_AGE_KEY=''${AGE_KEY:?}" | "''${M4[@]}" | ${
          release "flux-crd" "flux-system" "root"
        } | "''${KUSTOMIZE[@]}" | ${vars.shell.ageEncrypt "flux-init.yml"}
      '';
}
