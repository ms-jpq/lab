{
  pkgs,
  tools,
  fixturePackage,
  renderer,
  encrypted,
  ...
}:
let
  inherit (pkgs) lib;
  sources = pkgs.linkFarm "lab-packages" (
    lib.genAttrs' (fixturePackage ./machines/lab).imports (
      src: lib.nameValuePair (baseNameOf src) ((fixturePackage src).out or src)
    )
  );
  machine = pkgs.runCommand "lab-install" { nativeBuildInputs = [ tools ]; } ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    mkdir -p packages machines var
    ln -s ${tools} var/nix
    cp -R ${./machines/lab} machines/lab
    chmod -R u+w machines
    rsync --recursive --links --perms --chmod=u+w --relative -- ${sources}/./*/ ./packages/
    PUBKEY="$(< ${encrypted}/host.pub)"
    for MODE in render encrypt; do
      ${renderer}/libexec/render.sh --mode "$MODE" --src . --dst . --pubkey "$PUBKEY" --credentials '*/etc/local/credentials/*' --facts ${encrypted}/facts
    done
    mv packages/nix/etc/local/nix "$out"
    cp machines/lab/hardware.nix "$out/hardware-configuration.nix"
    mv packages machines "$out/"
  '';
  nixpkgs.lib.nixosSystem =
    args: import (pkgs.path + "/nixos/lib/eval-config.nix") (args // { system = null; });
  system = (import "${machine}/flake.nix").outputs { inherit nixpkgs; };
in
system.nixosConfigurations.lab.config.system.build.toplevel
