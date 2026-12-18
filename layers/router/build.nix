import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/chrony
    ../../packages/router
    ../../packages/vb
    ../../packages/dnsmasq
    ../../packages/unbound
  ];
}
