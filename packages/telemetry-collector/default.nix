{ config, pkgs, ... }:
{
  imports = [ ../mtls ];

  nixos = {
    users.groups.telemetry.members = [
      "nginx"
      "prometheus"
    ];

    environment.systemPackages = with pkgs; [
      opentelemetry-collector-contrib
      prometheus
    ];

    systemd.services.grafana.environment.GF_PATHS_PLUGINS =
      config.services.grafana.settings.paths.plugins;

    services = {
      prometheus.enable = true;
      opentelemetry-collector = {
        enable = true;
        package = pkgs.opentelemetry-collector-contrib;
        configFile = "/etc/local/otel-collector/config.yml";
      };
      loki = {
        enable = true;
        configFile = "/etc/local/loki/conf.yml";
      };
      tempo = {
        enable = true;
        configFile = "/etc/local/tempo/conf.yml";
      };
      grafana = {
        enable = true;
        declarativePlugins = with pkgs.grafanaPlugins; [
          prometheus
          loki
          tempo
        ];
        settings.security.secret_key = "";
      };
    };
    environment.pathsToLink = [ "/share/grafana" ];
  };
}
