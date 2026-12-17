{ pkgs, ... }:
let
  localCerts = import ../local-certs { inherit pkgs; };
  nginx = pkgs.nginx.override {
    openssl = localCerts.openssl;
    withMail = true;
    modules = with pkgs.nginxModules; [
      moreheaders
      njs
      dav
    ];
  };
in
{
  packages = [
    nginx
    pkgs.apacheHttpd
    pkgs.coreutils
  ];

  nixos = {
    environment.etc."local/nginx/http.d/0-mime.nginx".source = "${nginx}/conf/mime.types";
    users = {
      users.nginx = {
        isSystemUser = true;
        group = "nginx";
      };
      groups.nginx = { };
    };
    systemd.services."0-nginx" = {
      restartTriggers = pkgs.lib.mkForce [ nginx ];
      reloadTriggers = [ ./etc/local/nginx ];
    };
  };
}
