{ tracks, ... }:
{
  packages = [ ];

  nixos = {
    services.openssh = {
      enable = true;
      settings.Include = "/etc/ssh/sshd_config.d/*.conf";
    };
    systemd.services = tracks [
      {
        unit = "sshd";
        pattern = "etc/ssh/sshd_config[.]d/.*[.]conf";
        reload = true;
      }
    ];
  };
}
