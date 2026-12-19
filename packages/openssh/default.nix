{ track, ... }:
{
  packages = [ ];

  nixos = {
    services.openssh = {
      enable = true;
      settings.Include = "/etc/ssh/sshd_config.d/*.conf";
    };
    systemd.services.sshd.reloadTriggers = track { pattern = "etc/ssh/sshd_config[.]d/.*[.]conf"; };
  };
}
