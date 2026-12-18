{ pkgs, ... }:
{
  packages = with pkgs; [
    qrencode
    wireguard-tools
    (linkFarm "wireguard-vb" {
      "lib/systemd/system/1-wg@.service" = "${../vb/lib/systemd/system}/1-vb@.service";
    })
  ];

  nixos = {
    boot.kernelModules = [ "wireguard" ];
    systemd.network.enable = true;
  };
}
