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

  out = utils.ageEncrypt {
    inherit pkgs vars;
    src = builtins.path {
      path = src;
      filter = path: _: baseNameOf path != "bootstrap.m4.yml";
    };
    file = bootstrap;
    nativeBuildInputs = with pkgs; [
      fluxcd
      gawk
      gnum4
    ];
    command = _: ''
      set -Eeuo pipefail
      shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

      COMPONENTS=(
        helm-controller
        kustomize-controller
        source-controller
      )
      IFS=, COMP="''${COMPONENTS[*]}"

      flux install --export --components "$COMP"
      ${vars.shell.decryptFacts} | ${renderer}/packages/unix/lib/libexec/m4/m4.sh ${./bootstrap.m4.yml}
    '';
  };
}
