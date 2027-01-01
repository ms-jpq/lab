{
  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
  };

  outputs =
    { nixpkgs, ... }:
    let
      hostName = import ./host.nix;
      configuration =
        { config, lib, ... }:
        {
          system = {
            stateVersion = config.system.nixos.release;

            autoUpgrade = {
              enable = true;
              flake = "path:/etc/local/nix";
              upgrade = false;
              randomizedDelaySec = "6h";
            };

            preSwitchChecks.closureDiff = ''
              set -Eeuo pipefail
              shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

              export -- NIX_CONFIG+=$'\nextra-experimental-features = nix-command'
              ${config.nix.package}/bin/nix store diff-closures /run/current-system "$1"
            '';
          };

          systemd = {
            tmpfiles.rules = [ "f /.die" ];

            services.nixos-upgrade.preStart = ''
              set -Eeuo pipefail
              shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

              ${config.nix.package}/bin/nix flake update --flake path:/etc/local/nix nixpkgs
            '';
          };

          networking.hostName = hostName;
          documentation.doc.enable = false;

          i18n.extraLocales = [
            "zh_CN.UTF-8/UTF-8"
            "en_CA.UTF-8/UTF-8"
          ];

          nix = {
            settings = {
              auto-optimise-store = true;
              max-jobs = "auto";
              experimental-features = [
                "nix-command"
                "flakes"
              ];
            };
            gc = {
              automatic = true;
              dates = "weekly";
              options = "--delete-older-than 14d";
            };
          };

          boot.loader = {
            systemd-boot = {
              enable = lib.mkDefault true;
              bootCounting = {
                enable = config.boot.loader.systemd-boot.enable;
                tries = 2;
              };
            };
            efi.canTouchEfiVariables = config.boot.loader.systemd-boot.enable;
          };
        };

      host = nixpkgs.lib.nixosSystem {
        modules = [
          ./hardware-configuration.nix
          ./libexec/packaging.nix
          configuration
        ];
      };
    in
    {
      nixosConfigurations.${hostName} = host;
      deploy.nodes.${hostName} = {
        hostname = hostName;
        remoteBuild = true;
        confirmTimeout = 60;
        profiles.system.path =
          let
            inherit (host) pkgs;
            src = pkgs.deploy-rs.src;
            deploy-rs = builtins.getFlake "tarball+${src.url}?narHash=${src.outputHash}";
            deployPkgs = deploy-rs.overlays.default (pkgs // { deploy-rs.deploy-rs = pkgs.deploy-rs; }) pkgs;
          in
          deployPkgs.deploy-rs.lib.activate.nixos host;
      };
    };
}
