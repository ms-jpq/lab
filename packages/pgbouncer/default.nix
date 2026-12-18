{ pkgs, ... }:
let
  pgbouncer = pkgs.pgbouncer.override {
    openssl = (import ../local-certs { inherit pkgs; }).openssl;
  };
in
{
  packages = [
    pkgs.bash
    pkgs.coreutils
    pkgs.gnused
    pkgs.moreutils
    pgbouncer
  ];

  nixos.services.pgbouncer = {
    enable = true;
    package = pgbouncer;
  };
}
