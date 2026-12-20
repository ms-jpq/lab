{ tracks, ... }:
{
  packages = [ ];
  nixos.systemd.services = tracks [
    {
      unit = "nginx";
      pattern = "etc/local/(default/.*[.]mtls[.]env|mtls/.*)";
      reload = true;
    }
  ];
}
