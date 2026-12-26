{
  pkgs,
  src,
  vars,
  ...
}@args:
let
  utils = import ../utils.nix;
  renderer = utils.renderer pkgs;
  inherit ((import ../k3s args).passthru) bootstrap;
in
{
  imports = [ ../k3s ];

  passthru.init-flux-sops = utils.initSharedLocalSecret {
    inherit pkgs vars;
    name = "flux-sops";
    outputFile = "\${1:?}.sops.agekey";
    runtimeInputs = [ pkgs.age ];
    shellSnippet = _: "age-keygen";
  };

  out = utils.ageEncrypt {
    inherit pkgs vars;
    src = builtins.path {
      path = src;
      filter = path: _: !(pkgs.lib.hasSuffix ".m4.yml" path);
    };
    outputFile = bootstrap;
    nativeBuildInputs = with pkgs; [
      fluxcd
      gawk
      gnum4
    ];
    shellSnippet = _: ''
      COMPONENTS=(
        helm-controller
        kustomize-controller
        source-controller
      )

      FACTS="$(${vars.shell.decryptFacts})"
      CLUSTER="$(sed -E -n -e 's/^ENV_K3S_CLUSTER=//p' <<< "$FACTS")"
      AGE_KEY="$(${vars.shell.gpgDecrypt} < "${vars.encrypted}/''${CLUSTER:?}.sops.agekey.asc" | base64 --wrap=0)"

      IFS=, COMP="''${COMPONENTS[*]}"
      flux install --export --components "$COMP"
      {
        printf -- '%s\n' "$FACTS"
        printf -- '%s\n' "SEC_FLUX_SOPS_AGE_KEY=$AGE_KEY"
      } | ${renderer}/packages/unix/lib/libexec/m4/m4.sh ${./bootstrap.m4.yml} ${./bootstrap.sec.m4.yml}
    '';
  };
}
