{
  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hardware = {
      url = "path:/etc/nixos/hardware-configuration.nix";
      flake = false;
    };
  };

  outputs =
    {
      nixpkgs,
      deploy-rs,
      hardware,
      ...
    }:
    let
      hostName = import ./host.nix;
      host = nixpkgs.lib.nixosSystem {
        modules = [
          (import hardware)
          ./configuration.nix
          { networking.hostName = hostName; }
        ];
      };
    in
    {
      nixosConfigurations.${hostName} = host;
      # https://github.com/serokell/deploy-rs/pull/207
      deploy.nodes.${hostName} = {
        hostname = hostName;
        remoteBuild = true;
        confirmTimeout = 60;
        profiles.system.path =
          let
            deployPkgs = import nixpkgs {
              inherit (host.pkgs.stdenv.hostPlatform) system;
              overlays = [
                deploy-rs.overlays.default
                (_: prev: {
                  deploy-rs = {
                    inherit (host.pkgs) deploy-rs;
                    inherit (prev.deploy-rs) lib;
                  };
                })
              ];
            };
          in
          deployPkgs.deploy-rs.lib.activate.nixos host;
      };
    };
}
