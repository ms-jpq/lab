{ pkgs, ... }:
{
  packages = with pkgs; [
    (llama-cpp.override { vulkanSupport = true; })
  ];

  nixos = {
    users.groups.nginx = { };
  };
}
