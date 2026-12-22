{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      python3Packages.rtslib-fb
    ];

    services.target.enable = true;
    systemd.services = tracks [
      {
        unit = "iscsi-target";
        nixValues = [ pkgs.python3Packages.rtslib-fb ];
        replace = true;
      }
      {
        unit = "6-cgi-iscsi.sh@";
        replace = true;
      }
      {
        unit = "iscsi-target";
        patterns = [ "etc/local/iscsi/main[.]json" ];
        reload = true;
      }
    ];
    environment.etc."target/saveconfig.json".enable = false;
  };
}
