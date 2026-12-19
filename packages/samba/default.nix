{ pkgs, track, ... }:
{
  packages = [ ];

  nixos = {
    services.samba = {
      enable = true;
      nmbd.enable = false;
      winbindd.enable = false;
    };
    environment.etc."samba/smb.conf".source = pkgs.lib.mkForce ./etc/samba/smb.conf;
    systemd.services.samba-smbd.reloadTriggers = track {
      pattern = "etc/local/(samba/conf[.]d/.*|default/shares[.]smb[.]conf)";
    };
  };
}
