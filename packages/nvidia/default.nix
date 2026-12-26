{ pkgs, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      nvitop
      pciutils
    ];

    boot.kernelModules = [ "nvidia" ];
    services = {
      xserver.videoDrivers = [ "nvidia" ];
      k3s.manifests.nvidia-device-plugin = {
        target = "nvidia-device-plugin.yaml";
        source = ./etc/local/k3s/manifests/nvidia-device-plugin.yaml;
      };
    };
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
      "nvidia-kernel-modules"
      "nvidia-persistenced"
      "nvidia-x11"
    ];
  };
}
