{ watch, ... }:
{
  packages = [ ];

  nixos = {
    services.openssh = {
      enable = true;
      settings.Include = "/etc/ssh/sshd_config.d/*.conf";
    };
    systemd.services.sshd.reloadTriggers = watch "ssh/sshd_config[.]d/.*[.]conf";
  };
}
