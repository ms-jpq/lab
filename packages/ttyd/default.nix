{ pkgs, ... }:
{
  tracks = [
    {
      unit = "ttyd";
      patterns = [ "etc/local/default/ttyd[.]env" ];
      nixValues = [ pkgs.ttyd ];
      replace = true;
    }
  ];

  nixos = {
    environment.systemPackages = with pkgs; [ ttyd ];

    services.ttyd = {
      enable = true;
      writeable = true;
    };
  };
}
