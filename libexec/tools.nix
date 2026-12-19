let
  flake = (import ../flake.nix).outputs { };
  system = builtins.currentSystem;
in
rec {
  inherit (flake.packages.${system}) default;
  pkgs = flake.legacyPackages.${system};
  sh = "${default}/share/sh";
}
