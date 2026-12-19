{
  inputs.nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";

  outputs =
    { nixpkgs, ... }:
    let
      src = nixpkgs.legacyPackages.x86_64-linux.disko.src;
      disko = builtins.getFlake "tarball+${src.url}?narHash=${src.outputHash}";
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
