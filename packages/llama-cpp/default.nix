{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      (llama-cpp.override { vulkanSupport = true; })
    ];

    users.groups.nginx = { };
    systemd.services = tracks [
      {
        unit = "0-llama";
        pattern = "etc/local/default/llama[.]env";
      }
      {
        unit = "0-llama";
        pattern = "etc/local/default/model[.]llama[.]ini";
      }
    ];
  };
}
