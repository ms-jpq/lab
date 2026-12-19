{ pkgs, ... }:
{
  packages = with pkgs; [
    openssl
    openvpn
  ];
}
