{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  packages = [
    ../../packages/nfs-server
    ../../packages/samba
    ../../packages/iscsi-server
    ../../packages/avahi
    ../../packages/wsdd
  ];
}
