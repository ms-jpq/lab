{ pkgs, ... }:
{
  imports = [ ../mtls ];

  nixos = {
    environment.systemPackages = [
      pkgs.python3
      pkgs.versitygw
    ];
    users.groups.versitygw = { };
  };
}
