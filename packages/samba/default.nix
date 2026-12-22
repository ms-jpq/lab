{
  src,
  pkgs,
  tracks,
  ...
}:
{
  imports = [ ../media-user ];

  nixos = {
    services.samba = {
      enable = true;
      nmbd.enable = false;
      winbindd.enable = false;
    };
    environment.etc."samba/smb.conf".source = pkgs.lib.mkForce (src + "/etc/samba/smb.conf");
    systemd.services = tracks [
      {
        unit = "samba-smbd";
        pattern = "etc/samba/smb[.]conf";
        priority = pkgs.lib.mkForce;
      }
      {
        unit = "samba-smbd";
        pattern = "etc/local/samba/conf[.]d/.*[.]conf|lib/libexec/samba/conf[.]sh";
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
