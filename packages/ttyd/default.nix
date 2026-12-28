{ pkgs, ... }:
{
  imports = [ ../mtls ];

  tracks = [
    {
      unit = "ttyd";
      patterns = [ "etc/local/default/ttyd[.]env" ];
      nixValues = [ pkgs.ttyd ];
      replace = true;
    }
  ];

  nixos = {
    environment.systemPackages = [ pkgs.ttyd ];
    users.groups.ttyd = { };
  };
}
