{ network, ... }:
{
  name = "nftables-antispoof";
  nodes.machine = {
    imports = [ network.firewall ];
    networking.useDHCP = false;
    boot.kernel.sysctl = {
      "net.ipv4.ip_forward" = 1;
      "net.ipv6.conf.all.forwarding" = 1;
    };
    environment.etc."local/nftables/overlay.d/4-interfaces.nft".text = ''
      add element inet user external_ifs { wan }
      add element inet user authorized_input_ifs { authorized }
      add element inet user masq_ifs { authorized, vb, vb2 }
      add element inet user restricted_input_ports { udp . 8443 }
    '';
  };
  testScript = network.links + ''
    zones = {"lan": 1, "wan": 2, "authorized": 3, "vb": 4, "vb2": 5, "unclassified": 6}
    for zone, subnet in zones.items():
        link(zone, subnet=subnet)
        machine.succeed(f"ip netns exec {zone} ping -6 -c1 -W3 2001:db8:42:{subnet}::1")

    with subtest("IPv6 link-local traffic stays on its link"):
        machine.succeed(
            "ip -6 addr add fe80::1/64 dev authorized nodad",
            "ip -n authorized -6 addr add fe80::2/64 dev peer nodad",
            "ip netns exec authorized ping -6 -c1 -W3 -I fe80::2%peer fe80::1%peer",
            "ip -n wan -6 addr add fe80::4/64 dev peer nodad",
            "ip -6 route add fe80::4/128 dev wan",
            "ip -n authorized -6 route add fe80::4/128 via fe80::1 dev peer",
        )
        def scoped(address: str) -> str:
            return address + "%peer" if address.startswith("fe80:") else address

        for source, destination, expected in [
            ("2001:db8:42:3::2", "2001:db8:42:2::2", 1),
            ("fe80::2", "2001:db8:42:2::2", 0),
            ("2001:db8:42:3::2", "fe80::4", 0),
        ]:
            match = f"ip6 saddr {source} ip6 daddr {destination} udp dport 8443"
            target = f"UDP6:[{scoped(destination)}]:8443,bind=[{scoped(source)}]"
            machine.succeed(
                f"nft insert rule inet user preraw_base iifname authorized {match} counter",
                f"nft insert rule inet user postmangle_base oifname wan {match} counter",
                f"echo spot | ip netns exec authorized socat -u - {target},shut-none",
            )
            for chain, count in [("preraw_base", 1), ("postmangle_base", expected)]:
                machine.wait_until_succeeds(
                    f"nft -n list chain inet user {chain} | grep -F '{match} counter packets {count} '",
                    timeout=5,
                )

    with subtest("source addresses do not confer another interface's privileges"):
        machine.succeed(
            "nft 'add chain inet user delivered { type filter hook input priority 4; }'",
            "sysctl -w net.ipv4.conf.all.rp_filter=0",
        )
        for zone in zones:
            machine.succeed(f"sysctl -w net.ipv4.conf.{zone}.rp_filter=0")

        def check(zone: str, *, source: str, destination: str, stage: str, allowed: bool) -> None:
            family = "ip6" if ":" in source else "ip"
            match = f"{family} saddr {source} {family} daddr {destination} udp dport 8443"
            for chain in ["preraw_base", stage]:
                machine.succeed(f"nft insert rule inet user {chain} iifname {zone} {match} counter")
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

            machine.succeed(
                f"nft reset rules inet user preraw_base | grep -F 'missing counter packets {int(not allowed)} '"
            )

        check("authorized", source="10.42.3.2", destination="10.42.1.1", stage="delivered", allowed=True)
        for zone, subnet in zones.items():
            for claimed, prefix in zones.items():
                with subtest(f"{zone} ingress with {claimed} source"):
                    allowed = zone == claimed
                    host = 2 if allowed else 90 + subnet
                    v4 = f"10.42.{prefix}.{host}"
                    v6 = f"2001:db8:42:{prefix}::{host}"
                    if not allowed:
                        machine.succeed(
                            f"ip -n {zone} addr add {v4}/32 dev peer",
                            f"ip -n {zone} -6 addr add {v6}/128 dev peer nodad",
                        )
                    check(zone, source=v4, destination=f"10.42.{subnet}.1", stage="preraw_overlay", allowed=allowed)
                    check(zone, source=v6, destination=f"2001:db8:42:{subnet}::1", stage="preraw_overlay", allowed=allowed)
                    if zone != "wan":
                        check(zone, source=v4, destination="10.42.2.2", stage="forward_overlay", allowed=allowed)

        with subtest("ULA sources follow the reverse route on every interface"):
            machine.succeed(
                "ip -6 route add fd42::/64 dev vb",
                "ip -n wan -6 addr add fd42::99/128 dev peer nodad",
                "ip -n vb -6 addr add fd42::2/128 dev peer nodad",
            )
            check("wan", source="fd42::99", destination="2001:db8:42:2::1", stage="preraw_overlay", allowed=False)
            check("vb", source="fd42::2", destination="2001:db8:42:4::1", stage="preraw_overlay", allowed=True)
  '';
}
