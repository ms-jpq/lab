{ pkgs, ... }:
{
  nixos.environment.systemPackages = with pkgs; [ prometheus-node-exporter ];
  nixos.services.prometheus.exporters.node.enable = true;
}
