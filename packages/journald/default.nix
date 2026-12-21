{ pkgs, ... }:
let
  digits = map toString (pkgs.lib.range 0 9);
  prefixes = digits ++ map (n: "z${n}") digits;
  dropins = map (prefix: "lib/systemd/system/${prefix}-.service.d/z-0-journald.conf") prefixes;
in
{
  nixos = {
    systemd.packages = [
      (pkgs.linkFarm "journald" (pkgs.lib.genAttrs dropins (_: ./overrides.conf)))
    ];
    services.journald.gateway = {
      enable = true;
      merge = true;
    };
  };
}
