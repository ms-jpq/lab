{ lib, ... }:
{
  imports = [
    ./libexec/packaging.nix
  ]
  ++ lib.optional (builtins.pathExists ./machine.nix) ./machine.nix;

  system.stateVersion = "26.11";

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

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
}
