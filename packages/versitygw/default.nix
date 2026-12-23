{ pkgs, ... }:
{
  imports = [ ../mtls ];

  nixos = {
    environment.systemPackages = [ pkgs.versitygw ];
    users.groups.versitygw = { };
  };
}
