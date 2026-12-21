args:
let
  network = import ../network.nix args;
in
{
  name = "router-dns";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [ network.router ];
    environment.etc."local/nftables/overlay.d/3-dnsmasq.nft".source =
      ../../packages/router/etc/local/nftables/overlay.d/3-dnsmasq.nft;
  };
  testScript = network.links + ''
    link("lan", 1)
    link("wan", 2)
    machine.succeed(
        "dnsmasq --conf-file=/dev/null --no-resolv --no-hosts --bind-interfaces "
        "--listen-address=127.0.0.1 --port=1053 --host-record=spot.example,10.42.2.2,2001:db8:42:2::2",
        "mkdir -p /run/local/dnsmasq/lan/conf.d",
        "cp ${../../packages/router/etc/local/dnsmasq/conf.d/1-nftset.conf} /run/local/dnsmasq/lan/conf.d/",
    )
    start_dnsmasq()
    for family, record, address in [(4, "A", "10.42.2.2"), (6, "AAAA", "2001:db8:42:2::2")]:
        bind = address if family == 4 else f"[{address}]"
        machine.succeed(f"ip netns exec wan socat TCP{family}-LISTEN:8080,bind={bind},reuseaddr,fork EXEC:cat >&/dev/null &")
        connect = f"nc -{family} -zw2 {address} 8080"
        machine.wait_until_succeeds(connect, timeout=15)
        probe = "ip netns exec lan " + connect
        element = f"inet user dns_resolved_v{family} '{{ {address} }}'"
        machine.fail("nft get element " + element)
        machine.succeed(probe)
        answer = machine.succeed(f"ip netns exec lan dig +short @10.42.1.1 spot.example {record}")
        assert answer.strip() == address, answer
        machine.succeed("nft get element " + element, probe)
        machine.succeed("nft delete element " + element)
        machine.succeed(probe)
  '';
}
