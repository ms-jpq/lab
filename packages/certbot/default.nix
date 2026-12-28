{ pkgs, ... }:
{
  nixos = {
    environment.systemPackages = [ pkgs.certbot ];
    users = {
      groups.certbot = { };
      users.certbot = {
        isSystemUser = true;
        group = "certbot";
      };
    };
  };
}
