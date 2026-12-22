{ pkgs, ... }:
{
  imports = [ ../mtls ];

  nixos = {
    environment.systemPackages = [ pkgs.versitygw ];
    users.groups.nginx = { };
    users.users.versitygw = {
      isSystemUser = true;
      group = "nginx";
    };
  };
}
