{
  config,
  pkgs,
  ...
}:
{
  imports = [
    ../http-gateway
    ../local-certs
  ];

  tracks = [
    {
      unit = "nginx";
      patterns = [ "etc/local/credentials/mail[.]domain[.]js[.]age[.]hash" ];
      replace = true;
    }
  ]
  ++
    map
      (unit: {
        inherit unit;
        patterns = [ "etc/local/credentials/mail[.]domain[.]age[.]hash" ];
      })
      [
        "dovecot"
        "exim"
      ];

  nixos =
    let
      versions = {
        dovecot_config_version = config.services.dovecot2.package.version;
        dovecot_storage_version = config.services.dovecot2.package.version;
      };
    in
    {
      environment.systemPackages = with pkgs; [
        php
        (linkFarm "mail-webapps" { "share/webapps/roundcube" = roundcube; })
      ];
      services = {
        exim = {
          enable = true;
          spoolDir = "/var/lib/local/exim";
          package = pkgs.exim.overrideAttrs (old: {
            postConfigure = (old.postConfigure or "") + ''
              printf -- '%s' SUPPORT_PROXY=yes >> Local/Makefile
            '';
          });
          config = ''
            dmarc_tld_file = ${pkgs.publicsuffix-list}/share/publicsuffix/public_suffix_list.dat
            .include /etc/local/exim/exim.conf
          '';
        };
        dovecot2 = {
          enable = true;
          settings = versions;
          configFile = pkgs.writeText "dovecot.conf" (
            pkgs.lib.generators.toKeyValue { } versions + "!include /etc/local/dovecot/dovecot.conf\n"
          );
        };
        phpfpm.pools.roundcube = {
          user = "roundcube";
          settings.include = "/etc/local/roundcube/php-fpm.conf";
        };
      };

      users = {
        users = {
          vmail = {
            isSystemUser = true;
            group = "vmail";
          };
          roundcube = {
            isSystemUser = true;
            group = "roundcube";
          };
        };
        groups = {
          vmail = { };
          roundcube = { };
          nginx = { };
        };
      };
      environment.pathsToLink = [ "/share/webapps/roundcube" ];
      environment.etc."local/roundcube/fastcgi_params".source = "${pkgs.nginx}/conf/fastcgi_params";
    };
}
