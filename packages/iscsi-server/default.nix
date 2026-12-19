{ pkgs, trackEtc, ... }:
{
  packages = with pkgs; [
    python3Packages.rtslib-fb
    targetcli-fb
  ];

  nixos = {
    services.target.enable = true;
    systemd.services.iscsi-target.reloadTriggers = trackEtc {
      pattern = "local/default/shares[.]iscsi[.]yml";
    };
    environment.etc."target/saveconfig.json".enable = false;
  };
}
