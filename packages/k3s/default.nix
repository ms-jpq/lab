{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      k9s
      nftables
    ];

    services.k3s.enable = true;
    systemd.services = tracks [
      { pattern = "etc/local/credentials/otel-collector[.]yml[.]enc"; }
      {
        pattern = "etc/local/default/k3s[.]env";
      }
    ];
  };
}
