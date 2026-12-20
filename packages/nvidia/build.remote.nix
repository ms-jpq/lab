{ pkgs, ... }:
{
  packages = with pkgs; [
    nvitop
    pciutils
  ];

  nixos = {
    boot.kernelModules = [ "nvidia" ];
    services.xserver.videoDrivers = [ "nvidia" ];
    hardware = {
      graphics.enable = true;
      nvidia = {
        modesetting.enable = false;
        nvidiaPersistenced = true;
        nvidiaSettings = false;
        open = false;
        videoAcceleration = false;
      };
    };
    nixpkgs.config.allowUnfreePackages = [
      "nvidia-persistenced"
      "nvidia-x11"
    ];
  };
}
