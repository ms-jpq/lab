{
  pkgs,
  src,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
  renderer = utils.renderer pkgs;
  release = "bash ${./share/bootstrap}/helm-release.sh kube-system";
in
{
  imports = [ ../k3s ];

  passthru.init-flux-sops = utils.initSharedLocalSecret {
    inherit pkgs vars;
    name = "flux-sops";
    runtimeInputs = [ pkgs.age ];
    shellSnippets."k8s/\${1:?}.sops.agekey" = _: "age-keygen";
  };

  out = utils.ageEncrypt {
    inherit pkgs vars;
    src = builtins.path {
      path = src;
      filter = path: _: path != "${toString src}/share/bootstrap";
    };
    nativeBuildInputs = with pkgs; [
      fluxcd
      gawk
      gnum4
      jq
    ];
    shellSnippets = {
      "flux-install.yml" = _: ''
        flux install --export --components source-controller,kustomize-controller,helm-controller | ${release} flux-install
      '';

      "flux-init.yml" = _: ''
        FACTS="$(${vars.shell.decryptFacts})"
        CLUSTER="$(sed -E -n -e 's/^ENV_K3S_CLUSTER=//p' <<< "$FACTS")"
        AGE_KEY="$(${vars.shell.gpgDecrypt} < "${vars.encrypted}/k8s/''${CLUSTER:?}.sops.agekey.asc" | base64 --wrap=0)"
        M4=(${renderer}/packages/unix/lib/libexec/m4/m4.sh ${./share/bootstrap/etc/local/credentials/init.sec.m4.yml})

        printf -- '%s\n' "$FACTS" "SEC_FLUX_SOPS_AGE_KEY=''${AGE_KEY:?}" | "''${M4[@]}" | ${release} flux-init
      '';
    };
  };
}
