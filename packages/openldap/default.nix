{ pkgs, ... }:
{
  imports = [ ../mtls ];

  tracks = [
    {
      unit = "slapd";
      patterns = [ "etc/local/credentials/data[.]ldif[.]age[.]hash" ];
    }
  ];

  nixos = {
    environment = {
      etc.schema.source = "${pkgs.openldap}/etc/schema";
      systemPackages = [
        pkgs.openldap
        (pkgs.writers.writePython3Bin "openldap-auth" {
          libraries = [ pkgs.python3Packages.python-ldap ];
        } (builtins.readFile ./lib/libexec/openldap/http-proxy.py))
      ];
    };
    systemd.packages = [ pkgs.openldap ];
    users = {
      groups.openldap = { };
      users.openldap = {
        isSystemUser = true;
        group = "openldap";
      };
    };
  };
}
