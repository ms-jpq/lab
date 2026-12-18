{ pkgs, ... }:
{
  packages = with pkgs; [
    microsocks
    ndisc6
    wireguard-tools
    (linkFarm "router-lan" {
      "lib/systemd/system/1-lan@.service" = "${../vb/lib/systemd/system}/1-vb@.service";
    })
  ];

  nixos.services.unbound.package = pkgs.unbound-with-systemd.override { withDoH = true; };
}
