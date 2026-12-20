{
  pkgs,
  src,
  tracks,
  ...
}:
let
  digits = map toString (pkgs.lib.range 0 9);
  prefixes = digits ++ map (n: "z${n}") digits;
  dropins = map (prefix: "lib/systemd/system/${prefix}-.service.d/z-0-journald.conf") prefixes;
in
{
  nixos = {
    systemd.packages = [
      (pkgs.linkFarm "journald" (
        pkgs.lib.genAttrs dropins (_: src + "/etc/local/journald/overrides.conf")
      ))
    ];
    systemd.services = tracks [
      {
        unit = "systemd-journald";
        pattern = "etc/systemd/journald[.]conf[.]d/.*";
        reload = true;
      }
    ];
    services.journald.gateway = {
      enable = true;
      merge = true;
    };
  };
}
