{ pkgs, ... }:
{
  imports = [
    ../dnsmasq
    ../local-certs
    ../vb
  ];

  nixos.environment.systemPackages = [ pkgs.openvpn ];
  nixos.systemd.packages = with pkgs; [ openvpn ];
}
