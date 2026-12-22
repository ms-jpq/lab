{ pkgs, ... }:
{
  imports = [
    ../certbot
    ../console
    ../mtls
    ../nginx
  ];

  tracks = [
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

  nixos.environment.systemPackages = with pkgs; [ apacheHttpd ];
}
