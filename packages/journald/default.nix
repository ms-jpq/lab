{
  pkgs,
  src,
  tracks,
  ...
}:
{
  nixos = {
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

  out = pkgs.runCommand "journald" { } ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    for PREFIX in {0..9} z{0..9}; do
      install -Dm644 -- ${src}/etc/local/journald/overrides.conf "$out/lib/systemd/system/$PREFIX-.service.d/0-journald.conf"
    done
    cp --recursive -- ${src}/. "$out/"
  '';
}
