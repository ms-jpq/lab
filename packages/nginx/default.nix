{ pkgs, ... }:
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
  tracks = [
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

  nixos = {
    environment = {
      systemPackages = with pkgs; [
        nginx
      ];
      etc = {
        "local/nginx/fastcgi_params".source = "${nginx}/conf/fastcgi_params";
        "local/nginx/http.d/0-mime.nginx".source = "${nginx}/conf/mime.types";
      };
    };

    services.nginx = {
      enable = true;
      package = nginx;
    };
  };
}
