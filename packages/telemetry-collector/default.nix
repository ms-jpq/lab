{
  config,
  pkgs,
  tracks,
  ...
}:
let
  service = unit: directory: {
    inherit unit;
    patterns = [ "etc/local/${directory}/.*" ];
    replace = true;
    nixValues = [ (config.services.${unit}.package or pkgs.${unit}) ];
  };
in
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

    systemd.services = pkgs.lib.mkMerge [
      { grafana.environment.GF_PATHS_PLUGINS = config.services.grafana.settings.paths.plugins; }
      (tracks [
        (service "grafana" "grafana")
        (service "loki" "loki")
        (service "opentelemetry-collector" "otel-collector")
        (service "prometheus" "prometheus")
        (service "tempo" "tempo")
      ])
    ];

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
