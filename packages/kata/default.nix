{ pkgs, ... }:
let
  copyForLocalDropIns = source: {
    inherit source;
    mode = "0444";
  };
in
{
  imports = [ ../k3s ];

  nixos.environment = {
    systemPackages = [ pkgs.kata-runtime ];
    etc."local/kata/configuration-qemu.toml" =
      copyForLocalDropIns "${pkgs.kata-runtime}/share/defaults/kata-containers/configuration-qemu.toml";
  };
}
