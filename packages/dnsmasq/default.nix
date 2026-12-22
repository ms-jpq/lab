{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      dnsmasq
    ];

    services.dnsmasq = {
      enable = true;
      resolveLocalQueries = false;
    };
    systemd.services = {
      dnsmasq.enable = false;
    }
    // tracks [
      {
        unit = "2-dnsmasq@";
        pattern = "etc/local/dnsmasq/.*[.]conf|lib/libexec/dnsmasq/.*[.]sh|etc/local/credentials/1-cname[.]conf[.]age[.]hash";
        priority = files: pkgs.lib.mkForce ([ pkgs.dnsmasq ] ++ files);
      }
      {
        unit = "2-dnsmasq@";
        pattern = "etc/local/default/([^/]+)[.]dnsmasq[.]env";
      }
    ];
  };
}
