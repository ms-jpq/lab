{
  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    hardware = {
      url = "path:/etc/nixos/hardware-configuration.nix";
      flake = false;
    };
  };

  outputs =
    { nixpkgs, hardware, ... }:
    let
      hostName = import ./host.nix;
    in
    {
      nixosConfigurations.${hostName} = nixpkgs.lib.nixosSystem {
        modules = [
          (import hardware)
          ./configuration.nix
          { networking.hostName = hostName; }
        ];
      };
    };
}
