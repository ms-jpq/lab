{ pkgs, ... }:
{
  packages = [ pkgs.prometheus-node-exporter ];

  nixos.services.prometheus.exporters.node.enable = true;
}
