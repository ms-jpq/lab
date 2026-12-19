{ pkgs, watch, ... }:
{
  packages = with pkgs; [
    (llama-cpp.override { vulkanSupport = true; })
  ];

  nixos = {
    users.groups.nginx = { };
    systemd.services."0-llama".restartTriggers = watch "local/default/llama[.]env";
  };
}
