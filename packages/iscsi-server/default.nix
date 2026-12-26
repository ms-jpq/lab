{ pkgs, ... }:
{
  tracks = [
    {
      unit = "iscsi-target";
      nixValues = [ pkgs.python3Packages.rtslib-fb ];
      replace = true;
    }
    {
      unit = "6-cgi-iscsi.sh@";
      replace = true;
    }
    {
      unit = "iscsi-target";
      patterns = [ "etc/local/iscsi/main[.]json" ];
      reload = true;
    }
  ];

  nixos = {
    environment = {
      systemPackages = with pkgs; [
        python3Packages.rtslib-fb
      ];
      etc."target/saveconfig.json".enable = false;
    };

    services.target.enable = true;
  };
}
