{ ... }:
{
  packages = [ ];

  nixos = {
    services.grafana = {
      enable = true;
      settings.security.secret_key = "";
    };
    environment.pathsToLink = [ "/share/grafana" ];
  };
}
