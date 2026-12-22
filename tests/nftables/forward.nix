{ package, pkgs, ... }:
let
  rules = ../../packages/nftables/etc/local/nftables;
in
{
  name = "nftables-forward";
  requiredFeatures.kvm = false;
  nodes.firewall = {
    networking.useDHCP = false;
    networking.dhcpcd.denyInterfaces = [
      "guest"
      "backend"
      "docker*"
      "br-*"
      "veth*"
      "cni*"
      "flannel*"
      "ordinary"
    ];
    imports = [ (package ../../packages/nftables).nixos ];
    boot.kernel.sysctl."net.ipv4.ip_forward" = 1;
    environment.systemPackages = [
      pkgs.netcat-openbsd
      pkgs.socat
    ];
    users.groups.squid = { };
    users.users.squid = {
      isSystemUser = true;
      group = "squid";
    };
    users.groups.telemetry = { };
    users.users.telemetry = {
      isSystemUser = true;
      group = "telemetry";
    };
    systemd.packages = [ (pkgs.linkFarm "nftables-units" { lib = ../../packages/nftables/lib; }) ];
    systemd.targets.sysinit.wants = [ "nftables@overlay.service" ];
    environment.etc = {
      "local/nftables/base.d".source = rules + "/base.d";
      "local/nftables/overlay.d/0-chains.nft".source = rules + "/overlay.d/0-chains.nft";
      "local/nftables/overlay.d/3-docker.nft".source =
        ../../packages/docker/etc/local/nftables/overlay.d/3-docker.nft;
      "local/nftables/overlay.d/3-ipp.nft".source =
        ../../packages/cups/etc/local/nftables/overlay.d/3-ipp.nft;
      "local/nftables/overlay.d/3-k3s.nft".source =
        ../../packages/k3s/etc/local/nftables/overlay.d/3-k3s.nft;
      "local/nftables/overlay.d/3-squid.nft".source =
        ../../packages/squid/etc/local/nftables/overlay.d/3-squid.nft;
      "local/nftables/overlay.d/5-otel.nft".source =
        ../../packages/telemetry-collector/etc/local/nftables/overlay.d/5-otel.nft;
      "local/nftables/overlay.d/3-router.nft".source =
        ../../packages/router/etc/local/nftables/overlay.d/3-router.nft;
    };
  };
  testScript = ''
    firewall.wait_for_unit("nftables@overlay.service")
    firewall.wait_for_unit("multi-user.target")
    for interface, network in [("guest", "10.42.0"), ("backend", "192.0.2")]:
        firewall.succeed(
            f"ip netns add {interface}",
            f"ip link add {interface} type veth peer name peer netns {interface}",
            f"ip link set {interface} up",
            f"ip addr add {network}.1/24 dev {interface}",
            f"ip -n {interface} link set peer up",
            f"ip -n {interface} addr add {network}.2/24 dev peer",
            f"ip -n {interface} route add default via {network}.1",
        )

    for port in [22, 80, 8008, 9000, 29999, 30000, 32767, 32768]:
        firewall.succeed(
            f"ip netns exec backend socat TCP-LISTEN:{port},reuseaddr,fork EXEC:cat >&/dev/null &"
        )
        firewall.wait_until_succeeds(f"nc -zw2 192.0.2.2 {port}", timeout=15)

    guest = "ip netns exec guest "
    probe = guest + "nc -zw2 192.0.2.2 "
    with subtest("input authorization grants no forwarding"):
        firewall.succeed("nft add element inet user authorized_input_ifs '{ guest }'")
        firewall.fail(probe + "29999", probe + "30000", probe + "32767", probe + "32768")
        firewall.succeed("nft delete element inet user authorized_input_ifs '{ guest }'")

    with subtest("WAN load balancer exclusions take precedence over forwarding permissions"):
        firewall.succeed("nft add element inet user pass_v4 '{ tcp . 8008 . 192.0.2.2, tcp . 9000 . 192.0.2.2 }'")
        firewall.succeed(probe + "8008", probe + "9000")
        firewall.succeed("nft add element inet user external_ifs '{ guest }'")
        firewall.fail(probe + "8008", probe + "9000")
        firewall.succeed("nft delete element inet user external_ifs '{ guest }'")
        firewall.succeed("nft flush set inet user pass_v4")

    with subtest("managed interfaces can forward SSH only to WAN by default"):
        firewall.succeed("nft add element inet user masq_ifs '{ guest }'")
        firewall.fail(probe + "22", probe + "29999")
        firewall.succeed("nft add element inet user external_ifs '{ backend }'", probe + "22", probe + "29999")
        firewall.succeed(
            "nft delete element inet user external_ifs '{ backend }'",
            "nft delete element inet user masq_ifs '{ guest }'",
        )

    with subtest("LAN DNS and NTP are redirected to the local service"):
        firewall.succeed("nft add element inet user masq_ifs '{ guest }'")
        for transport, port in [("TCP", 53), ("UDP", 53), ("UDP", 123)]:
            firewall.succeed(
                f"socat {transport}-LISTEN:{port},bind=10.42.0.1,reuseaddr,fork EXEC:cat >&/dev/null &"
            )
            echo = f"echo local | {guest}socat -T2 - {transport}:192.0.2.2:{port}"
            firewall.wait_until_succeeds(echo + " | grep -qx local", timeout=15)
        firewall.succeed("nft delete element inet user masq_ifs '{ guest }'")
        for interfaces in ["transit_ifs", "authorized_input_ifs"]:
            firewall.succeed(f"nft add element inet user {interfaces} '{{ guest }}'")
            firewall.fail(guest + "nc -zw2 192.0.2.2 53")
            firewall.succeed(f"nft delete element inet user {interfaces} '{{ guest }}'")

    with subtest("Squid and telemetry may only use the DNS port on the stub"):
        for transport in ["UDP", "TCP"]:
            for port in [53, 9053]:
                firewall.succeed(f"socat {transport}-LISTEN:{port},bind=127.0.0.53,reuseaddr,fork EXEC:cat >&/dev/null &")
                probe_dns = f"socat -T2 - {transport}:127.0.0.53:{port} | grep -qx stub"
                firewall.wait_until_succeeds("echo stub | " + probe_dns, timeout=15)
                for user in ["squid", "telemetry"]:
                    check = firewall.succeed if port == 53 else firewall.fail
                    check(f"echo stub | runuser -u {user} -- " + probe_dns)
        firewall.fail("runuser -u squid -- nc -zw2 10.42.0.1 53")

    with subtest("DNS and telemetry replies still traverse later output rules"):
        firewall.succeed("runuser -u telemetry -- socat TCP-LISTEN:9054,bind=127.0.0.1,reuseaddr,fork EXEC:cat >&/dev/null &")
        reply = "echo reply | socat -T2 - TCP:127.0.0.1:9054,connect-timeout=2 | grep -qx reply"
        firewall.wait_until_succeeds(reply, timeout=15)
        firewall.succeed(
            "nft add rule inet user output_overlay ip daddr 127.0.0.53 tcp dport 53 reject",
            "nft add rule inet user output_overlay meta skgid telemetry ct direction reply reject",
        )
        firewall.fail(reply)
        for user in ["squid", "telemetry"]:
            firewall.fail(f"echo stub | runuser -u {user} -- socat -T2 - TCP:127.0.0.53:53 | grep -qx stub")

    with subtest("Squid may initiate HTTP connections only on WAN"):
        squid = "runuser -u squid -- nc -zw2 192.0.2.2 "
        for interfaces in ["transit_ifs", "authorized_input_ifs"]:
            firewall.succeed(f"nft add element inet user {interfaces} '{{ backend }}'")
            firewall.fail(squid + "80", squid + "8008")
            firewall.succeed(f"nft delete element inet user {interfaces} '{{ backend }}'")
        firewall.succeed("nft add element inet user external_ifs '{ backend }'")
        firewall.succeed(squid + "80", squid + "8008")
        firewall.succeed("nft delete element inet user external_ifs '{ backend }'")

    with subtest("Squid can reply to LAN clients"):
        firewall.succeed(
            "nft add element inet user authorized_input_ifs '{ guest }'",
            "nft add element inet user restricted_input_ports '{ tcp . 3129 }'",
            "runuser -u squid -- socat TCP-LISTEN:3129,bind=10.42.0.1,reuseaddr,fork EXEC:cat >&/dev/null &",
        )
        firewall.wait_until_succeeds(f"echo reply | {guest}socat -T2 - TCP:10.42.0.1:3129 | grep -qx reply")
        firewall.succeed(
            "nft delete element inet user restricted_input_ports '{ tcp . 3129 }'",
            "nft delete element inet user authorized_input_ifs '{ guest }'",
        )

    with subtest("Docker and K3s can forward traffic without accessing restricted services"):
        firewall.succeed("nft add element inet user forward_ports '{ tcp . 8008 }'")
        for port in [631, 10250]:
            firewall.succeed(f"socat TCP-LISTEN:{port},reuseaddr,fork EXEC:cat >&/dev/null &")
            firewall.wait_until_succeeds(f"nc -zw2 10.42.0.1 {port}", timeout=15)
        ipp = guest + "nc -zw2 10.42.0.1 631"
        kubelet = guest + "nc -zw2 10.42.0.1 10250"
        firewall.succeed("nft add element inet user authorized_input_ifs '{ guest }'", ipp, kubelet)
        firewall.succeed("nft delete element inet user authorized_input_ifs '{ guest }'")
        firewall.fail(ipp, kubelet)
        current = "guest"
        for name in ["docker0", "br-test", "cni0", "veth0", "flannel.1"]:
            with subtest(name):
                firewall.succeed(
                    f"ip link set {current} down",
                    f"ip link set {current} name {name}",
                    f"ip link set {name} up",
                )
                current = name
                firewall.succeed(probe + "8008")
                firewall.fail(ipp, kubelet, probe + "22", probe + "29999", probe + "30000")
                firewall.succeed("nft add element inet user external_ifs '{ backend }'")
                firewall.succeed(probe + "22", probe + "29999")
                firewall.succeed("nft delete element inet user external_ifs '{ backend }'")
  '';
}
