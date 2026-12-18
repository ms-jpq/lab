{ pkgs, ... }:
{
  packages = [
    (pkgs.llama-cpp.override { cudaSupport = true; })
  ];

  nixos = {
    users.groups.www-data = { };
    nixpkgs.config.allowUnfreePackages = [
      "cccl"
      "cuda_crt"
      "cuda_cudart"
      "cuda_nvcc"
      "cuda_nvrtc"
      "libcublas"
      "libnvvm"
    ];
  };
}
