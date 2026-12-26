{ config, pkgs, ... }:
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

  nixos = {
    # TODO: https://github.com/NixOS/nixpkgs/issues/322911
    systemd.services.guacamole-server.serviceConfig.BindReadOnlyPaths = [
      "${config.services.guacamole-server.package}/lib:${pkgs.freerdp}/lib/freerdp3"
    ];

    services = {
      guacamole-server = {
        enable = true;
        inherit host;
        # TODO: GUACAMOLE-2328
        package = pkgs.guacamole-server.overrideAttrs (
          old:
          pkgs.lib.optionalAttrs (old.version == "1.6.0-unstable-2026-08-16") {
            version = "1.6.0-unstable-2026-09-11";
            src = fetchTarball {
              url = "https://codeload.github.com/apache/guacamole-server/tar.gz/9111f16fd1a88c4222dc825da4e8d5a25a97b232";
              sha256 = "sha256-bbJtRhlRhQgxpAGl7s0W+0Hq+VkqEs7W2SYf93WIy6s=";
            };
          }
        );
      };
      guacamole-client = {
        enable = true;
        settings.guacd-hostname = host;
        userMappingXml = "/run/credentials/tomcat.service/user-mapping.xml";
      };
      tomcat = {
        jdk = pkgs.jre_headless;
        baseDir = "/run/tomcat";
      };
    };
  };
}
