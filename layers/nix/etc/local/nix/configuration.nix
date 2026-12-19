{ config, lib, ... }:
{
  imports = [
    ./libexec/packaging.nix
  ]
  ++ lib.optional (builtins.pathExists ./machine.nix) ./machine.nix;

  system.preSwitchChecks.closureDiff = ''
    ${config.nix.package}/bin/nix store diff-closures /run/current-system "$1"
  '';

  nix = {
    settings = {
      auto-optimise-store = true;
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
  };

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
