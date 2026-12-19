{ pkgs, track, ... }:
{
  packages = with pkgs; [
    (llama-cpp.override { vulkanSupport = true; })
  ];

  nixos = {
    users.groups.nginx = { };
    systemd.services."0-llama".restartTriggers = track {
      pattern = "etc/local/default/(llama[.]env|model[.]llama[.]ini)";
    };
  };
}
