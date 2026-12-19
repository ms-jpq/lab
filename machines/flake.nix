{
  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, disko, ... }:
    let
      machines = builtins.filter (name: builtins.pathExists ./${name}/disko.nix) (
        builtins.attrNames (builtins.readDir ./.)
      );
    in
    {
      nixosConfigurations = nixpkgs.lib.genAttrs machines (
        import ./installer.nix { inherit nixpkgs disko; }
      );
    };
}
