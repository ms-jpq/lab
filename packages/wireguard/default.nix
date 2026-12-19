{ pkgs, trackEtc, ... }:
{
  packages = with pkgs; [
    qrencode
    wireguard-tools
  ];

  nixos = {
    boot.kernelModules = [ "wireguard" ];
    systemd.network.enable = true;
    systemd.services."1-wg@".reloadTriggers = trackEtc {
      pattern = "local/default/.*[.]wg(-server)?[.]env";
    };
  };
}
