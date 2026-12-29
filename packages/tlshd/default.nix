{ pkgs, ... }:
{
  imports = [ ../mtls ];

  tracks = [
    {
      patterns = [
        "etc/local/tlshd/.*"
        "etc/local/mtls/ca[.]crt"
        "etc/local/credentials/mtls[.]pem[.]age[.]hash"
      ];
    }
  ];

  nixos = {
    environment.systemPackages = [ pkgs.ktls-utils ];
    systemd.packages = [ pkgs.ktls-utils ];
  };
}
