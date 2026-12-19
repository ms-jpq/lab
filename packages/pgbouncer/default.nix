{ pkgs, tracks, ... }:
let
  pgbouncer = pkgs.pgbouncer.override {
    openssl = (import ../local-certs { inherit pkgs; }).openssl;
  };
in
{
  packages = with pkgs; [
    pgbouncer
  ];

  nixos = {
    services.pgbouncer = {
      enable = true;
      package = pgbouncer;
    };
    systemd.services = tracks [
      {
        pattern = "etc/local/default/.*[.]postgresql[.]env";
        reload = true;
      }
    ];
  };
}
