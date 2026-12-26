{ pkgs, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [ prometheus-node-exporter ];
    services.prometheus.exporters.node.enable = true;
  };
}
