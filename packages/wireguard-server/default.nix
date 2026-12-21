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
        unit = "1-wg@";
        pattern = "etc/local/credentials/([^/]+)[.]wg-server[.]age[.]hash";
      }
      {
        unit = "1-wg@";
        pattern = "etc/local/default/.*[.]wg[.]env";
        reload = true;
      }
    ];
  };
}
