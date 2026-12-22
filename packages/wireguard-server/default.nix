{ pkgs, tracks, ... }:
{
  imports = [
    ../dnsmasq
    ../vnet
  ];

  nixos = {
    system.activationScripts.wireguardServerState = ''
      for DIR in /var/{lib,cache}/local/wireguard; do
        if [[ -d $DIR && ! -L $DIR ]]; then
          mv -T --update=none-fail -- "$DIR" "$DIR-server" || exit 1
          ln -sT -- wireguard-server "$DIR"
        fi
      done
    '';

    users.groups.wireguard.members = [ "nginx" ];
    environment.systemPackages = with pkgs; [
      qrencode
      wireguard-tools
    ];
    systemd.packages = with pkgs; [ wireguard-tools ];

    boot.kernelModules = [ "wireguard" ];
    systemd.services = tracks [
      {
        unit = "3-wireguard";
        replace = true;
      }
      {
        unit = "1-ip-alloc@w\\x2d0";
        replace = true;
      }
      {
        unit = "0-wg-private-key";
        nixValues = [ pkgs.wireguard-tools ];
        replace = true;
      }
      {
        unit = "1-wg@";
        patterns = [
          "etc/local/vnet/@[.]network"
          "etc/local/vnet/@[.]netdev"
        ];
        nixValues = [ pkgs.wireguard-tools ];
        replace = true;
      }
      {
        unit = "1-wg@";
        patterns = [ "etc/local/credentials/([^/]+)[.]wg-server[.]age[.]hash" ];
      }
      {
        unit = "1-wg@";
        patterns = [
          "etc/local/default/.*[.]wg[.]env"
          "etc/local/wireguard-server/.*"
          "lib/libexec/wireguard-server/alloc[.]sh"
          "lib/libexec/vnet/ip64alloc[.]sh"
        ];
        nixValues = [ pkgs.qrencode ];
        reload = true;
      }
    ];
  };
}
