{ trackEtc, ... }:
{
  packages = [ ];

  nixos = {
    services.openssh = {
      enable = true;
      settings.Include = "/etc/ssh/sshd_config.d/*.conf";
    };
    systemd.services.sshd.reloadTriggers = trackEtc { pattern = "ssh/sshd_config[.]d/.*[.]conf"; };
  };
}
