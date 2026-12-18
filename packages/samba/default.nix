{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    gettext
    gnused
    util-linux
  ];

  nixos = {
    services.samba = {
      enable = true;
      nmbd.enable = false;
      winbindd.enable = false;
    };
    environment.etc."samba/smb.conf".source = pkgs.lib.mkForce ./etc/samba/smb.conf;
    systemd.services.samba-smbd.restartTriggers = [ ./etc/samba ];
  };
}
