{ pkgs, ... }:
{
  imports = [
    ../certbot
    ../console
    ../mtls
    ../nginx
  ];

  nixos.environment.systemPackages = with pkgs; [ apacheHttpd ];
}
