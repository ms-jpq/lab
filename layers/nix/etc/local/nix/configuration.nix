{
  imports = [ ./libexec/packaging.nix ];

  system.stateVersion = "26.11";

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  boot.loader = {
    systemd-boot = {
      enable = true;
      bootCounting.enable = true;
    };
    efi.canTouchEfiVariables = true;
  };
}
