{
  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    hardware = {
      url = "path:/etc/nixos/hardware-configuration.nix";
      flake = false;
    };
  };

  outputs =
    {
      nixpkgs,
      hardware,
      ...
    }:
    let
      hostName = import ./host.nix;
      configuration =
        { config, ... }:
        {
          system.stateVersion = "26.11";
          networking.hostName = hostName;

          systemd.tmpfiles.rules = [ "f /.die" ];

          system.preSwitchChecks.closureDiff = ''
            set -Eeuo pipefail
            shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

            export -- NIX_CONFIG+=$'\nextra-experimental-features = nix-command'
            ${config.nix.package}/bin/nix store diff-closures /run/current-system "$1"
          '';

          nix = {
            settings = {
              auto-optimise-store = true;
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
              enable = true;
              bootCounting = {
                enable = true;
                tries = 2;
              };
            };
            efi.canTouchEfiVariables = true;
          };
        };

      host = nixpkgs.lib.nixosSystem {
        modules = [
          (import hardware)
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
