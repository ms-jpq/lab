{ pkgs, tracks, ... }:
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
    systemd.services = pkgs.lib.mkMerge [
      { nginx.restartTriggers = pkgs.lib.mkForce [ nginx ]; }
      (tracks [
        {
          pattern = "etc/local/nginx/.*[.](nginx|js)";
          reload = true;
        }
        {
          pattern = "etc/local/default/allow[.]js";
          reload = true;
        }
      ])
    ];
  };
}
