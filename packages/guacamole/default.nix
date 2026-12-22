{ pkgs, ... }:
let
  host = "127.0.0.53";
in
{
  tracks = [
    {
      unit = "tomcat";
      patterns = [ "etc/local/credentials/user-mapping[.]xml[.]age[.]hash" ];
    }
  ];

  nixos.users.groups.nginx = { };

  nixos.services = {
    guacamole-server = {
      enable = true;
      inherit host;
    };
    guacamole-client = {
      enable = true;
      settings.guacd-hostname = host;
      userMappingXml = "/run/credentials/tomcat.service/user-mapping.xml";
    };
    tomcat = {
      jdk = pkgs.jre_headless;
      baseDir = "/run/tomcat";
      serverXml = builtins.readFile ./server.xml;
    };
  };
}
