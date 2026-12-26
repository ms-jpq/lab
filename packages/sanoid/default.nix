{ pkgs, ... }:
let
  templates =
    with pkgs;
    linkFarm "sanoid-templates" {
      "lib/systemd/system/2-sanoid@.service" = "${sanoid.src}/packages/debian/sanoid.service";
      "lib/systemd/system/2-sanoid@.timer" = "${sanoid.src}/packages/debian/sanoid.timer";
    };
  tools = with pkgs; [
    sanoid
    templates
  ];
in
{
  nixos = {
    environment.systemPackages = tools;
    systemd.packages = [ templates ];
  };
}
