{ pkgs, tracks, ... }:
{
  packages = [ ];

  nixos = {
    services.samba = {
      enable = true;
      nmbd.enable = false;
      winbindd.enable = false;
    };
    environment.etc."samba/smb.conf".source = pkgs.lib.mkForce ./etc/samba/smb.conf;
    systemd.services = tracks [
      {
        unit = "samba-smbd";
        pattern = "etc/local/samba/conf[.]d/.*";
        reload = true;
      }
      {
        unit = "samba-smbd";
        pattern = "etc/local/default/shares[.]smb[.]conf";
        reload = true;
      }
    ];
  };
}
