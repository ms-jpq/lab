{ pkgs, ... }:
{
  packages = with pkgs; [
    cudaPackages.cuda_cudart
    cudaPackages.libcublas
    kmod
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
      "cccl"
      "cuda_crt"
      "cuda_cudart"
      "cuda_nvcc"
      "cuda_nvrtc"
      "libcublas"
      "libnvvm"
      "nvidia-persistenced"
      "nvidia-x11"
    ];
  };
}
