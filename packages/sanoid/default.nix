{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    sanoid
    coreutils
    (linkFarm "sanoid-templates" {
      "lib/systemd/system/sanoid@.service" = "${sanoid.src}/packages/debian/sanoid.service";
      "lib/systemd/system/sanoid@.timer" = "${sanoid.src}/packages/debian/sanoid.timer";
    })
  ];
}
