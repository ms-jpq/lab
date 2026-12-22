{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      python3Packages.rtslib-fb
    ];

    services.target.enable = true;
    systemd.services = pkgs.lib.mkMerge [
      {
        iscsi-target.restartTriggers = pkgs.lib.mkForce [ pkgs.python3Packages.rtslib-fb ];
        "6-cgi-iscsi.sh@".restartTriggers = pkgs.lib.mkForce [ ];
      }
      (tracks [
        {
          unit = "iscsi-target";
          pattern = "etc/local/iscsi/main[.]json";
          reload = true;
        }
      ])
    ];
    environment.etc."target/saveconfig.json".enable = false;
  };
}
