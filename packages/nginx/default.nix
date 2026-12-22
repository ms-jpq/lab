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
    systemd.services = tracks [
      {
        nixValues = [ nginx ];
        replace = true;
      }
      {
        patterns = [
          "etc/local/nginx/.*[.]nginx"
          "etc/local/nginx/.*[.]js"
        ];
        reload = true;
      }
    ];
  };
}
