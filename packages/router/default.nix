{ pkgs, ... }:
{
  packages = with pkgs; [
    dnsdist
    microsocks
    ndisc6
    wireguard-tools
    (linkFarm "router-lan" {
      "lib/systemd/system/1-lan@.service" = "${../vb/lib/systemd/system}/1-vb@.service";
    })
  ];

  nixos.services.dnsdist.enable = true;
}
