import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/wireguard
    ../../packages/vb
    ../../packages/dnsmasq
  ];
}
