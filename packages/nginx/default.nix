{ pkgs, tracks, ... }:
let
  nginx = pkgs.nginx.override {
    withMail = true;
    modules = with pkgs.nginxModules; [
      moreheaders
      njs
    ];
  };
in
{
  nixos = {
    environment.systemPackages = with pkgs; [
      nginx
    ];

    services.nginx = {
      enable = true;
      package = nginx;
    };
    environment.etc."local/nginx/http.d/0-mime.nginx".source = "${nginx}/conf/mime.types";
    systemd.services = pkgs.lib.mkMerge [
      { nginx.restartTriggers = pkgs.lib.mkForce [ nginx ]; }
      (tracks [
        {
          pattern = "etc/local/credentials/(mtls[.]pem|allow[.]js|htpasswd[.]secret|1-xray[.]nginx|.*[.]htpasswd)[.]age[.]hash";
          priority = pkgs.lib.mkForce;
        }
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
