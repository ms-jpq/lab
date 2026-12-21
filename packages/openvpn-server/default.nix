{ pkgs, ... }:
{
  imports = [
    ../dnsmasq
    ../local-certs
    ../vb
  ];

  nixos.environment.systemPackages = [ pkgs.openvpn ];
  nixos.systemd.packages = with pkgs; [ openvpn ];
  nixos.system.activationScripts.openvpnServerState = ''
    if [[ -d /var/lib/local/openvpn && ! -L /var/lib/local/openvpn ]]; then
      mv -T --update=none-fail -- /var/lib/local/{openvpn,openvpn-server} || exit 1
      ln -sT -- openvpn-server /var/lib/local/openvpn
    fi
  '';
}
