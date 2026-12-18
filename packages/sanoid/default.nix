{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    sanoid
    coreutils
    (linkFarm "sanoid-templates" {
      "lib/systemd/system/2-sanoid@.service" = "${sanoid.src}/packages/debian/sanoid.service";
      "lib/systemd/system/2-sanoid@.timer" = "${sanoid.src}/packages/debian/sanoid.timer";
    })
  ];
}
