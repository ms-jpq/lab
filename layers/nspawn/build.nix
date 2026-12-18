import ../../libexec/building.nix {
  src = ./.;
  layers = [ ../btrfs ];
  packages = [
    ../../packages/nspawn
    ../../packages/nixos-guest
    ../../packages/vb
    ../../packages/dnsmasq
  ];
}
