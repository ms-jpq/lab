{ pkgs, trackEtc, ... }:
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
  packages = with pkgs; [
    nginx
  ];

  nixos = {
    services.nginx = {
      enable = true;
      package = nginx;
    };
    environment.etc."local/nginx/http.d/0-mime.nginx".source = "${nginx}/conf/mime.types";
    systemd.services.nginx = {
      restartTriggers = pkgs.lib.mkForce [ nginx ];
      reloadTriggers = trackEtc { pattern = "local/(nginx/.*[.](nginx|js)|default/allow[.]js)"; };
    };
  };
}
