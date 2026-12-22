{ pkgs, ... }:
{
  imports = [ ../mtls ];

  nixos = {
    users.groups = {
      grafana-http.members = [
        "nginx"
        "prometheus"
      ];
      tempo-otlp = { };
    };

    environment.systemPackages = with pkgs; [
      opentelemetry-collector-contrib
      prometheus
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
        settings.security.secret_key = "";
      };
    };
    environment.pathsToLink = [ "/share/grafana" ];
  };
}
