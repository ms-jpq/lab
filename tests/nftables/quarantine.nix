args:
let
  network = import ../network.nix args;
in
{
  name = "nftables-quarantine";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [ network.firewall ];
    environment.etc."local/nftables/overlay.d/3-qbittorrent.nft".source =
      ../../packages/qbittorrent/etc/local/nftables/overlay.d/3-qbittorrent.nft;
    environment.etc."local/default/qbt.netns.env".source =
      ../../packages/qbittorrent/etc/local/default/qbt.netns.env;
    networking.useDHCP = false;
    boot.kernel.sysctl."net.ipv4.ip_forward" = 1;
    boot.kernel.sysctl."net.ipv6.conf.all.forwarding" = 1;
  };
  testScript = network.links + ''
    machine.wait_for_unit("nftables@overlay.service")
    link("jail", 1)
    link("other", 2)
    jail = "ip netns exec jail "
    other = "ip netns exec other "
    machine.succeed(
        "nft add element inet user transit_ifs '{ jail }'",
        "nft add element inet user external_ifs '{ other }'",
        "nft add element inet user exposed_input_ports '{ udp . 9000 }'",
        "socat UDP4-RECVFROM:9000,fork EXEC:cat >/dev/null 2>&1 &",
    )
    # Keep IPv6 neighbor discovery independent of the ICMPv6 policy under test.
    for name, subnet in [("jail", 1), ("other", 2)]:
        prefix = f"2001:db8:42:{subnet}::"
        mac = f"02:00:00:00:0{subnet}"
        machine.succeed(
            f"ip -n {name} link set peer address {mac}:02",
            f"ip -6 neigh replace {prefix}2 lladdr {mac}:02 dev {name} nud permanent",
            f"ip -n {name} -6 neigh replace {prefix}1 lladdr {mac}:01 dev peer nud permanent",
        )
    udp = "echo probe | " + jail + "socat -T1 - UDP4:10.42.1.1:9000,sourceport=9001 | grep probe"
    targets = ["10.42.1.1", "10.42.2.2", "2001:db8:42:1::1", "2001:db8:42:2::2"]
    ping = "ping -c1 -W1 "
    with subtest("control probes succeed before quarantine"):
        machine.wait_until_succeeds(udp, timeout=10)
        for target in targets:
            machine.succeed(jail + ping + target)

    machine.succeed("nft add element inet user quarantined_ifs '{ jail }'")
    with subtest("even an established flow initiated inside is blocked"):
        machine.fail(udp)
    with subtest("no host or forwarded destinations are exempt"):
        for target in targets:
            machine.fail(jail + ping + target)
    with subtest("host and forwarded requests still receive replies"):
        for target in ["10.42.1.2", "2001:db8:42:1::2"]:
            machine.succeed(ping + target, other + ping + target)
    with subtest("quarantine replies still traverse later rules"):
        machine.succeed("nft add rule inet user premangle_base iifname jail icmp type echo-reply drop")
        machine.fail(ping + "10.42.1.2")
    with subtest("overlay reload clears stale membership"):
        machine.succeed("systemctl restart nftables@overlay", jail + ping + "10.42.1.1")
    with subtest("only qBittorrent's configured interface is quarantined after reload"):
        device = machine.succeed("sed -n 's/^ENV_NETDEV=//p' /etc/local/default/qbt.netns.env").strip()
        machine.succeed(f"""nft get element inet user quarantined_ifs '{{ "{device}" }}'""")
        machine.fail("nft get element inet user quarantined_ifs '{ wg0 }'")
  '';
}
