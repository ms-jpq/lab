{ pkgs, ... }:
{
  packages = with pkgs; [ prometheus-node-exporter ];

  nixos.services.prometheus.exporters.node.enable = true;
}
