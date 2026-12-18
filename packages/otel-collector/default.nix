{ pkgs, ... }:
{
  packages = [
    pkgs.opentelemetry-collector-contrib
    pkgs.systemd
  ];

  nixos.services.opentelemetry-collector = {
    enable = true;
    package = pkgs.opentelemetry-collector-contrib;
    configFile = "/etc/local/otel-collector/config.yml";
  };
}
