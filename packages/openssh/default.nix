{ ... }:
{
  tracks = [
    {
      unit = "sshd";
      patterns = [ "etc/ssh/sshd_config[.]d/.*[.]conf" ];
      reload = true;
    }
  ];

  nixos = {
    services.openssh = {
      enable = true;
      settings.Include = "/etc/ssh/sshd_config.d/*.conf";
    };
  };
}
