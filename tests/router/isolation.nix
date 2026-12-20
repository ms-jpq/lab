args:
let
  network = import ../network.nix args;
in
{
  name = "router-isolation";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [ network.router ];
    environment.etc."local/nftables/overlay.d/3-console.nft".source =
      ../../packages/console/etc/local/nftables/overlay.d/3-console.nft;
  };
  testScript = network.links + ''
    link("lan", 1)
    link("wan", 2)
    link("trusted", 3)
    start_dnsmasq()
    machine.succeed("ip netns exec wan ping -c1 10.42.1.1")
    for transport in ["+tcp", "+notcp"]:
        query = f"dig +short +tries=1 +time=2 {transport} @10.42.1.1 _gateway.lan.home.arpa A"
        assert machine.succeed("ip netns exec lan " + query).strip() == "10.42.1.1"
        machine.fail("ip netns exec wan " + query)

    machine.succeed("systemctl stop fixture.target 2-dnsmasq@lan.service")
    for protocol, port, allowed in [
        ("UDP4", 67, "lan"),
        ("UDP6", 547, "lan"),
        ("TCP4", 8443, "trusted"),
        ("UDP4", 8443, "trusted"),
    ]:
        address = "[2001:db8:42:1::1]" if protocol == "UDP6" else "10.42.1.1"
        machine.succeed(f"socat {protocol}-LISTEN:{port},bind={address},reuseaddr,fork EXEC:cat >&/dev/null &")
        def probe(zone):
            return f"echo spot | ip netns exec {zone} socat -T2 - {protocol}:{address}:{port} | grep -qx spot"
        machine.wait_until_succeeds(probe(allowed), timeout=10)
        machine.fail(probe("wan"))
        if allowed == "trusted":
            machine.fail(probe("lan"))

    with subtest("source addresses do not confer another interface's privileges"):
        machine.succeed(
            "nft 'add chain inet user delivered { type filter hook input priority 4; }'",
            "sysctl -w net.ipv4.conf.all.rp_filter=0",
        )
        for zone in ["lan", "wan", "trusted"]:
            machine.succeed(f"sysctl -w net.ipv4.conf.{zone}.rp_filter=0")

        def check(zone, source, destination, stage, allowed):
            family = "ip6" if ":" in source else "ip"
            match = f"{family} saddr {source} {family} daddr {destination} udp dport 8443"
            for chain in ["preraw_base", stage]:
                machine.succeed(f"nft add rule inet user {chain} iifname {zone} {match} counter")
            if family == "ip6":
                target = f"UDP6:[{destination}]:8443,bind=[{source}]"
            else:
                target = f"UDP4:{destination}:8443,bind={source}"
            machine.succeed(f"echo spot | ip netns exec {zone} socat -u - {target},shut-none")
            for chain, count in [("preraw_base", 1), (stage, int(allowed))]:
                machine.wait_until_succeeds(
                    f"nft -n list chain inet user {chain} | grep -F '{match} counter packets {count} '",
                    timeout=5,
                )

        check("wan", "10.42.2.2", "10.42.2.1", "preraw_machine", True)
        check("trusted", "10.42.3.2", "10.42.1.1", "delivered", True)
        check("lan", "10.42.1.2", "10.42.2.2", "forward_overlay", True)
        check("trusted", "10.42.3.2", "10.42.2.2", "forward_overlay", True)
        for zone, subnet in [("wan", 2), ("lan", 1), ("trusted", 3)]:
            for claimed in [1, 2, 3]:
                if claimed == subnet:
                    continue
                source = f"10.42.{claimed}.{90 + subnet}"
                machine.succeed(f"ip -n {zone} addr add {source}/32 dev peer")
                if zone == "wan":
                    check(zone, source, "10.42.2.1", "preraw_machine", False)
                else:
                    check(zone, source, "10.42.2.2", "forward_overlay", False)
                    if zone == "lan" and claimed == 3:
                        check(zone, source, "10.42.1.1", "delivered", False)

        check("wan", "2001:db8:42:2::2", "2001:db8:42:2::1", "preraw_machine", True)
        machine.succeed("ip -n wan -6 addr add fd42::99/128 dev peer nodad")
        check("wan", "fd42::99", "2001:db8:42:2::1", "preraw_machine", False)
  '';
}
