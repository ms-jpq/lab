{ nixpkgs, disko }:
name:
nixpkgs.lib.nixosSystem {
  modules = [
    disko.nixosModules.disko
    ./${name}/hardware-configuration.nix
    ./${name}/disko.nix
    { networking.hostName = name; }
  ];
}
