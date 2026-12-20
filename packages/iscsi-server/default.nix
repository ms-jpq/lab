{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      python3Packages.rtslib-fb
      targetcli-fb
    ];

    services.target.enable = true;
    systemd.services = tracks [
      {
        unit = "iscsi-target";
        pattern = "etc/local/iscsi/main[.]json";
        reload = true;
      }
    ];
    environment.etc."target/saveconfig.json".enable = false;
  };
}
