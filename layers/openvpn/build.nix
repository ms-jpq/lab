import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/openvpn
    ../../packages/vb
    ../../packages/dnsmasq
    ../../packages/local-certs
  ];
}
