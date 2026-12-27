{ pkgs, ... }@args:
let
  inherit (pkgs) lib;
  host = args // import ./utils.nix args;
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  guestArgs = args // {
    pkgs =
      import (builtins.fetchTarball (import ../packages/nix/etc/local/nix/flake.nix).inputs.nixpkgs.url)
        {
          system = "aarch64-linux";
        };
    package = guestUtils.fixturePackage;
  };
  guestUtils = import ./utils.nix guestArgs;
in
file:
let
  test = import file host;
in
if lib.isDerivation test then
  test
else
  pkgs.testers.runNixOSTest {
    imports = [ (if darwin then import file (guestArgs // guestUtils) else test) ];
    requiredFeatures.kvm = false;
    defaults.virtualisation = lib.mkIf darwin {
      qemu.options = [ "-display none" ];
      useNixStoreImage = true;
      writableStore = true;
    };
  }
