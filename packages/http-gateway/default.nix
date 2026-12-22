{ pkgs, tracks, ... }:
{
  imports = [
    ../certbot
    ../console
    ../mtls
    ../nginx
  ];

  nixos.environment.systemPackages = with pkgs; [ apacheHttpd ];
  nixos.systemd.services = tracks [
    {
      unit = "nginx";
      patterns = [
        "etc/local/credentials/allowlist[.]nginx[.]js[.]age[.]hash"
        "etc/local/credentials/htpasswd[.]secret[.]age[.]hash"
        "etc/local/credentials/.*[.]htpasswd[.]age[.]hash"
      ];
      replace = true;
    }
  ];
}
