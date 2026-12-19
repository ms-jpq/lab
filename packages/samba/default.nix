{ pkgs, trackEtc, ... }:
{
  packages = [ ];

  nixos = {
    services.samba = {
      enable = true;
      nmbd.enable = false;
      winbindd.enable = false;
    };
    environment.etc."samba/smb.conf".source = pkgs.lib.mkForce ./etc/samba/smb.conf;
    systemd.services.samba-smbd.reloadTriggers = trackEtc {
      pattern = "local/(samba/conf[.]d/.*|default/shares[.]smb[.]conf)";
    };
  };
}
