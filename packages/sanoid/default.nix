{ pkgs, ... }:
{
  packages = with pkgs; [
    sanoid
    (linkFarm "sanoid-templates" {
      "lib/systemd/system/2-sanoid@.service" = "${sanoid.src}/packages/debian/sanoid.service";
      "lib/systemd/system/2-sanoid@.timer" = "${sanoid.src}/packages/debian/sanoid.timer";
    })
  ];
}
