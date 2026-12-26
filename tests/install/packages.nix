{ pkgs, tools, ... }:
let
  inherit (pkgs) lib;
  renderer = (import ../../packages/utils.nix).renderer pkgs;
  inputs = import ../../packages/nix/etc/local/nix/libexec/build-inputs.nix;
  package =
    src:
    import src (inputs {
      inherit pkgs src vars;
    });
  vars = {
    machine = "lab";
    shellrc = "${tools}/share/sh";
    inherit encrypted;
    shell = {
      gpgEncrypt = "cat";
      gpgDecrypt = "cat";
      decryptFacts = "cat ${encrypted}/facts";
      ageEncrypt =
        fileName:
        lib.trim ''
          (
            DST="$out/etc/local/credentials"/${lib.escapeShellArg fileName}.age
            mkdir -p -- "''${DST%/*}"
            cat > ./credential
            ${pkgs.age}/bin/age --armor --encrypt --recipients-file ${encrypted}/host.pub < ./credential > "$DST"
            ${pkgs.b3sum}/bin/b3sum --no-names < ./credential > "$DST.hash"
          )
        '';
    };
  };
  encrypted =
    pkgs.runCommand "lab-test-facts"
      {
        nativeBuildInputs = [
          pkgs.openssh
          (package ../../packages/mtls).passthru.init-mtls-ca
          (package ../../packages/openvpn).passthru.init-tls-crypt
          (package ../../packages/flux).passthru.init-flux-sops
        ];
      }
      ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

        mkdir .encrypted
        ssh-keygen -q -t ed25519 -N "" -f host
        mv host.pub .encrypted/
        {
          echo ENV_MACHINE=lab
          sed -n -E '/^(ENV|SEC)_/p' ${../../packages}/**/examples/*.env
        } > .encrypted/facts
        CLUSTER="$(sed -n 's/^ENV_K3S_CLUSTER=//p' .encrypted/facts)"
        mtls-ca
        ovpn-tls-crypt
        flux-sops "$CLUSTER"
        mv .encrypted "$out"
      '';
  sources = pkgs.linkFarm "lab-packages" (
    lib.genAttrs' (package ./machines/lab).imports (
      src: lib.nameValuePair (baseNameOf src) ((package src).out or src)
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
