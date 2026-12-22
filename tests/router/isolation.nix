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
    environment.etc."local/nftables/overlay.d/3-mtls.nft".source =
      ../../packages/mtls/etc/local/nftables/overlay.d/3-mtls.nft;
  };
  testScript = network.links + ''
    link("lan", 1)
    link("wan", 2)
    link("lan2", 3)
    link("guest", 4)
    machine.wait_for_unit("nftables@overlay.service")
    machine.succeed("nft add element inet user masq_ifs '{ vb0 }'")

    for stage in ["boot", "overlay", "base"]:
        with subtest(f"router interfaces after {stage}"):
            if stage != "boot":
                # Remove only the LAN entries so stale membership cannot mask a missing registration.
                for group in ["authorized_input_ifs", "masq_ifs"]:
                    machine.succeed(f"nft delete element inet user {group} '{{ lan, lan2 }}'")
                machine.succeed(f"systemctl restart nftables@{stage}.service")
                machine.wait_for_unit("nftables@overlay.service")

            for group in ["authorized_input_ifs", "masq_ifs"]:
                for interface in ["lan", "lan2"]:
                    machine.succeed(f"nft get element inet user {group} '{{ {interface} }}'")
                machine.fail(f"nft get element inet user {group} '{{ wan }}'")
            machine.succeed("nft get element inet user masq_ifs '{ vb0 }'")
            machine.fail("nft get element inet user authorized_input_ifs '{ vb0 }'")

    machine.succeed("nft add element inet user transit_ifs '{ guest }'")
    start_dnsmasq()
    machine.succeed("ip netns exec wan ping -c1 10.42.1.1")
    for transport in ["+tcp", "+notcp"]:
        query = f"dig +short +tries=1 +time=2 {transport} @10.42.1.1 _gateway.lan.home.arpa A"
        assert machine.succeed("ip netns exec lan " + query).strip() == "10.42.1.1"
        machine.fail("ip netns exec wan " + query)
        machine.fail("ip netns exec guest " + query)

    machine.succeed("systemctl stop fixture.target 2-dnsmasq@lan.service")
    for protocol, port in [
        ("UDP4", 67),
        ("UDP6", 547),
        ("UDP4", 5353),
        ("UDP4", 123),
        ("TCP4", 8443),
        ("UDP4", 8443),
    ]:
        address = "[2001:db8:42:1::1]" if protocol == "UDP6" else "10.42.1.1"
        # NTP redirects to the ingress interface's address.
        for bind in [address, "10.42.3.1"] if port == 123 else [address]:
            machine.succeed(f"socat {protocol}-LISTEN:{port},bind={bind},reuseaddr,fork EXEC:cat >&/dev/null &")
        def probe(zone):
            return f"echo spot | ip netns exec {zone} socat -T2 - {protocol}:{address}:{port} | grep -qx spot"
        for interface in ["lan", "lan2", "wan", "guest"]:
            allowed = protocol == "TCP4" if port == 8443 else interface in ["lan", "lan2"]
            if allowed:
                machine.wait_until_succeeds(probe(interface), timeout=10)
            else:
                machine.fail(probe(interface))
  '';
}
