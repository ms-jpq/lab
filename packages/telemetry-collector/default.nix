{
  config,
  pkgs,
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

  tracks = [
    (service "grafana" "grafana")
    {
      unit = "0-grafana-mcp";
      patterns = [ "lib/systemd/system/0-grafana-mcp[.]service" ];
      nixValues = [ pkgs.mcp-grafana ];
    }
    (service "loki" "loki")
    (service "opentelemetry-collector" "otel-collector")
    (service "prometheus" "prometheus")
    (service "tempo" "tempo")
  ];

  nixos = {
    users.groups.telemetry.members = [
      "nginx"
      "prometheus"
    ];

    environment = {
      systemPackages = with pkgs; [
        mcp-grafana
        opentelemetry-collector-contrib
        prometheus
      ];
      pathsToLink = [ "/share/grafana" ];
    };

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
  };
}
