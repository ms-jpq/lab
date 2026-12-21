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
      pattern = "etc/local/credentials/(allowlist[.]nginx[.]js|htpasswd[.]secret|.*[.]htpasswd)[.]age[.]hash";
      priority = pkgs.lib.mkForce;
    }
  ];
}
