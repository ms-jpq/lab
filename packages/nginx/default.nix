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
    pkgs.coreutils
  ];

  nixos = {
    services.nginx = {
      enable = true;
      package = nginx;
    };
    environment.etc."local/nginx/http.d/0-mime.nginx".source = "${nginx}/conf/mime.types";
    systemd.services.nginx = {
      restartTriggers = pkgs.lib.mkForce [ nginx ];
      reloadTriggers = [ ./etc/local/nginx ];
    };
  };
}
