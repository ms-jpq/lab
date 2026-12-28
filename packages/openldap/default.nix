{ pkgs, ... }:
{
  imports = [ ../mtls ];

  nixos = {
    environment = {
      systemPackages = [ pkgs.openldap ];
      etc."local/openldap/schema".source = "${pkgs.openldap}/etc/schema";
    };
    systemd = {
      packages = [ pkgs.openldap ];
      targets.multi-user.wants = [ "slapd.service" ];
    };
    users = {
      groups.openldap = { };
      users.openldap = {
        isSystemUser = true;
        group = "openldap";
      };
    };
  };
}
