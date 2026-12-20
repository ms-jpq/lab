{
  inputs.encrypted = {
    url = "path:./.encrypted";
    flake = false;
  };

  outputs =
    inputs:
    let
      inherit (inputs) encrypted;
      src = fetchTarball "https://github.com/ms-jpq/shell_rc/archive/refs/heads/wang.tar.gz";
      inherit (import src { }) channels toolchains;
      inherit (channels) stable;

      nix = stable.buildEnv {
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
            ++ toolchains.nix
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
          ])
          ++ stable.lib.optional stable.stdenv.hostPlatform.isLinux stable.acl;
        postBuild = ''ln -sTnfr -- ${src} "$out/share/sh"'';
      };
    in
    {
      nixosModules.gpg-builder = {
        programs.gnupg.agent = {
          enable = true;
          enableExtraSocket = true;
        };
      };
      legacyPackages.${builtins.currentSystem} = stable;
      packages.${builtins.currentSystem}.default = nix;
      devShells.${builtins.currentSystem}.default = stable.mkShellNoCC {
        packages = [ nix ];
      };
      machines = builtins.mapAttrs (
        machine: _:
        import ./libexec/building.nix {
          src = ./machines + "/${machine}";
          inherit encrypted;
        }
      ) (import ./libexec/machines.nix);
    };
}
