{ pkgs, trackEtc, ... }:
{
  packages = with pkgs; [
    (llama-cpp.override { vulkanSupport = true; })
  ];

  nixos = {
    users.groups.nginx = { };
    systemd.services."0-llama".restartTriggers = trackEtc { pattern = "local/default/llama[.]env"; };
  };
}
