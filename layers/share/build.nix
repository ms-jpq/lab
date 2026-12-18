import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/nfs-server
    ../../packages/samba
    ../../packages/iscsi-server
    ../../packages/avahi
    ../../packages/wsdd
  ];
}
