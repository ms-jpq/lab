let
  flake = (import ../flake.nix).outputs { };
  system = builtins.currentSystem;
in
flake.packages.${system} // { pkgs = flake.legacyPackages.${system}; }
