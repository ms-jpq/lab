{ pkgs, ... }:
{
  nixos = {
    environment.systemPackages = [ pkgs.openldap ];
    systemd.packages = [ pkgs.openldap ];
    systemd.targets.multi-user.wants = [ "slapd.service" ];
    environment.etc."local/openldap/schema".source = "${pkgs.openldap}/etc/schema";
    users.groups.openldap = { };
    users.users.openldap = {
      isSystemUser = true;
      group = "openldap";
    };
  };
}
