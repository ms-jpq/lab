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
        patterns = [ "etc/samba/smb[.]conf" ];
        replace = true;
      }
      {
        unit = "samba-smbd";
        patterns = [
          "etc/local/default/shares[.]smb[.]conf"
          "etc/local/samba/conf[.]d/.*[.]conf"
          "lib/libexec/samba/conf[.]sh"
        ];
        reload = true;
      }
    ];
  };
}
