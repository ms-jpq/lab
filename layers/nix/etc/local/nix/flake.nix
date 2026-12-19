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
            inherit (host) pkgs;
            src = pkgs.deploy-rs.src;
            deploy-rs = builtins.getFlake "tarball+${builtins.head src.urls}?narHash=${src.outputHash}";
            deployPkgs = deploy-rs.overlays.default (pkgs // { deploy-rs.deploy-rs = pkgs.deploy-rs; }) pkgs;
          in
          deployPkgs.deploy-rs.lib.activate.nixos host;
      };
    };
}
