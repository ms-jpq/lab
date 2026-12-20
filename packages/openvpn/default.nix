{ pkgs, ... }:
{
  imports = [ ../local-certs ];

  nixos.environment.systemPackages = [ pkgs.openvpn ];
  nixos.systemd.packages = with pkgs; [ openvpn ];
}
