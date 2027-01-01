{ pkgs, ... }:
{
  tracks = [
    {
      unit = "2-dnsmasq@";
      patterns = [
        "etc/local/dnsmasq/conf[.]d/.*"
        "lib/libexec/dnsmasq/.*[.]sh"
        "etc/local/credentials/1-cname[.]conf[.]age[.]hash"
      ];
      replace = true;
      nixValues = [ pkgs.dnsmasq ];
    }
    {
      unit = "2-dnsmasq@";
      patterns = [
        "etc/local/dnsmasq/dhcp[.]hosts[.]d/.*"
        "etc/local/dnsmasq/dhcp[.]opts[.]d/.*"
        "etc/local/dnsmasq/hosts[.]d/.*"
      ];
      reload = true;
    }
    {
      unit = "2-dnsmasq@";
      patterns = [ "etc/local/default/([^/]+)[.]dnsmasq[.]env" ];
    }
  ];

  nixos = {
    environment.systemPackages = with pkgs; [
      dnsmasq
    ];

    services.dnsmasq = {
      enable = true;
      resolveLocalQueries = false;
    };
    systemd.services.dnsmasq.enable = false;
    systemd.services."2-dnsmasq@".stopIfChanged = false;
  };
}
