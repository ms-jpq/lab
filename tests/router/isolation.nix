args:
let
  network = import ../network.nix args;
in
{
  name = "router-isolation";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [ network.router ];
    environment.etc."local/nftables/overlay.d/3-avahi.nft".source =
      ../../packages/avahi/etc/local/nftables/overlay.d/3-avahi.nft;
    environment.etc."local/nftables/overlay.d/3-chrony.nft".source =
      ../../packages/chrony/etc/local/nftables/overlay.d/3-chrony.nft;
    environment.etc."local/nftables/overlay.d/3-console.nft".source =
      ../../packages/console/etc/local/nftables/overlay.d/3-console.nft;
  };
  testScript = network.links + ''
    link("lan", 1)
    link("wan", 2)
    link("authorized", 3)
    link("guest", 4)
    machine.succeed("nft add element inet user internal_ifs '{ guest }'")
    start_dnsmasq()
    machine.succeed("ip netns exec wan ping -c1 10.42.1.1")
    for transport in ["+tcp", "+notcp"]:
        query = f"dig +short +tries=1 +time=2 {transport} @10.42.1.1 _gateway.lan.home.arpa A"
        assert machine.succeed("ip netns exec lan " + query).strip() == "10.42.1.1"
        machine.fail("ip netns exec wan " + query)
        machine.fail("ip netns exec guest " + query)

    machine.succeed("systemctl stop fixture.target 2-dnsmasq@lan.service")
    for protocol, port, allowed in [
        ("UDP4", 67, "lan"),
        ("UDP6", 547, "lan"),
        ("UDP4", 5353, "lan"),
        ("UDP4", 123, "lan"),
        ("TCP4", 8443, "authorized"),
        ("UDP4", 8443, "authorized"),
    ]:
        address = "[2001:db8:42:1::1]" if protocol == "UDP6" else "10.42.1.1"
        machine.succeed(f"socat {protocol}-LISTEN:{port},bind={address},reuseaddr,fork EXEC:cat >&/dev/null &")
        def probe(zone):
            return f"echo spot | ip netns exec {zone} socat -T2 - {protocol}:{address}:{port} | grep -qx spot"
        machine.wait_until_succeeds(probe(allowed), timeout=10)
        machine.fail(probe("wan"))
        machine.fail(probe("guest"))
        if allowed == "authorized":
            machine.fail(probe("lan"))
  '';
}
