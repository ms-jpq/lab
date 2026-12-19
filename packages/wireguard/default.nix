{ pkgs, tracks, ... }:
{
  packages = with pkgs; [
    qrencode
    wireguard-tools
  ];

  nixos = {
    boot.kernelModules = [ "wireguard" ];
    systemd.network.enable = true;
    systemd.services = tracks [
      {
        unit = "1-wg@";
        pattern = "etc/local/default/.*[.]wg[.]env";
        reload = true;
      }
      {
        unit = "1-wg@";
        pattern = "etc/local/default/.*[.]wg-server[.]env";
        reload = true;
      }
    ];
  };
}
