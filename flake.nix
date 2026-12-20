{
  inputs = {
    encrypted = {
      url = "path:./.encrypted";
      flake = false;
    };
    shell_rc = {
      url = "github:ms-jpq/shell_rc/wang";
      flake = false;
    };
  };

  outputs =
    inputs:
    let
      system = builtins.currentSystem;
      shellRc = inputs.shell_rc.outPath;
      inherit (import shellRc { }) channels toolchains;
      inherit (channels) stable;
      inherit (stable) lib;
      buildInputs = import ./packages/nix/etc/local/nix/libexec/build-inputs.nix;
      package =
        src:
        import src (buildInputs {
          inherit src;
          pkgs = stable;
        });
      inherit (import ./packages/nix/etc/local/nix/libexec/utils.nix { inherit lib; }) listModules;
      machineNames = map baseNameOf (listModules ./machines);

      tools = stable.buildEnv {
        name = "lab-tools";
        paths =
          (
            with toolchains;
            conv
            ++ crypto
            ++ docker
            ++ javascript
            ++ m4
            ++ python
            ++ s3
            ++ sh
            ++ terraform
            ++ toml
            ++ nix
            ++ unix
          )
          ++ (with stable; [
            awscli2
            deploy-rs
            disko
            kompose
            kubectl
            kubernetes-helm
            kustomize
            nixos-anywhere
            rsync
            (linkFarm "shell-rc" { "share/sh" = shellRc; })
          ])
          ++ lib.optional stable.stdenv.hostPlatform.isLinux stable.acl;
      };

      discover =
        target:
        if target == "mtls-ca" then
          (package ./packages/mtls).passthru.init-ca
        else
          stable.writeShellApplication {
            name = "secrets-${target}";
            runtimeInputs = [ tools ];
            text = ''
              set -Eeuo pipefail
              shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

              exec ./libexec/discover.sh ${lib.escapeShellArg target}
            '';
          };
    in
    {
      nixosModules.gpg-builder.programs.gnupg.agent = {
        enable = true;
        enableExtraSocket = true;
      };
      legacyPackages.${system} = stable;
      packages.${system}.default = tools;
      devShells.${system}.default = stable.mkShellNoCC {
        packages = [ tools ];
      };
      secrets = lib.genAttrs (machineNames ++ [ "mtls-ca" ]) discover;
      machines = lib.genAttrs machineNames (
        machine:
        import ./libexec/building.nix {
          src = ./machines/${machine};
          pkgs = stable;
          inherit tools shellRc;
          inherit (inputs) encrypted;
        }
      );
    };
}
