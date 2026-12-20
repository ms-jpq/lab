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
          ]);
        postBuild = ''ln -sTnfr -- ${src} "$out/share/sh"'';
      };
    in
    {
      nixosModules.gpg-builder = { pkgs, ... }: {
        nix.settings.extra-sandbox-paths = [ "/run/S.gpg-agent=/run/user/1000/gnupg/S.gpg-agent.extra?" ];
        programs.gnupg.agent = {
          enable = true;
          enableExtraSocket = true;
        };
        systemd.user.sockets.gpg-agent-extra = {
          unitConfig.ConditionUser = "1000";
          socketConfig.ExecStartPost = [
            "${pkgs.acl}/bin/setfacl -m u:root:--x %t %t/gnupg"
            "${pkgs.acl}/bin/setfacl -m g:nixbld:rw- %t/gnupg/S.gpg-agent.extra"
          ];
        };
      };
      machines = builtins.mapAttrs (machine: _: import ./default.nix { inherit machine encrypted; }) (
        import ./libexec/machines.nix
      );
      legacyPackages.${builtins.currentSystem} = stable;
      packages.${builtins.currentSystem}.default = nix;
      devShells.${builtins.currentSystem}.default = stable.mkShellNoCC {
        packages = [ nix ];
      };
    };
}
