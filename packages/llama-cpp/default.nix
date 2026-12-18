{ pkgs, ... }:
{
  packages = with pkgs; [
    (llama-cpp.override { cudaSupport = true; })
  ];

  nixos = {
    users.groups.nginx = { };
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
