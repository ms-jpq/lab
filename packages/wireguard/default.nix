{ pkgs, track, ... }:
{
  packages = with pkgs; [
    qrencode
    wireguard-tools
  ];

  nixos = {
    boot.kernelModules = [ "wireguard" ];
    systemd.network.enable = true;
    systemd.services."1-wg@".reloadTriggers = track {
      pattern = "etc/local/default/.*[.]wg(-server)?[.]env";
    };
  };
}
