{ pkgs, trackEtc, ... }:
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
    systemd.services.pgbouncer.reloadTriggers = trackEtc {
      pattern = "local/default/.*[.]postgresql[.]env";
    };
  };
}
