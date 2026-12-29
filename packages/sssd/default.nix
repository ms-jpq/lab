{ config, pkgs, ... }:
let
  enabled = config.environment.etc ? "local/default/sssd.env";
in
{
  tracks = [
    {
      patterns = [
        "etc/local/default/sssd[.]env"
        "etc/local/sssd/sssd[.]conf"
      ];
    }
  ];

  nixos = {
    environment.systemPackages = pkgs.lib.optional enabled pkgs.sssd;
    system = pkgs.lib.mkIf enabled {
      nssModules = [ pkgs.sssd ];
      nssDatabases = {
        passwd = [ "sss" ];
        group = [ "sss" ];
      };
    };
  };
}
