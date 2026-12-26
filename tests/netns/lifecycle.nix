{ package, pkgs, ... }:
let
  netns = ../../packages/netns;
  units = pkgs.linkFarm "netns" { lib = netns + "/lib"; };
in
{
  name = "netns-lifecycle";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [ (package netns).nixos ];
    networking.useNetworkd = true;
    services = {
      resolved.enable = false;
      nginx = {
        enable = true;
        streamConfig = builtins.readFile (netns + "/etc/local/nginx/stream.d/1-netns-dns.nginx");
      };
    };
    systemd = {
      tmpfiles = {
        rules = [ "d /run/local/nginx 0700 nginx nginx -" ];
        packages = [ units ];
      };
      services = {
        nginx.serviceConfig.ReadWritePaths = [ "/run/local/nginx" ];
        kennel.serviceConfig = {
          Type = "exec";
          ExecStart = "${pkgs.coreutils}/bin/sleep infinity";
        };
      };
      packages = [ units ];
      generatorPath = with pkgs; [
        bash
        coreutils
        gettext
        gnused
        systemd
      ];
      units."1-link-netns@.service".text = ''
        [Service]
        Type=oneshot
        RemainAfterExit=yes
        ExecStart=-${pkgs.coreutils}/bin/cp /run/link.env ''${PROVIDER_ENV}
        ExecReload=${pkgs.coreutils}/bin/cp /run/link.env ''${PROVIDER_ENV}
      '';
    };
    environment = {
      systemPackages = with pkgs; [
        (linkFarm "envsubst2" { "bin/envsubst2.sh" = ../../packages/unix/bin/envsubst2.sh; })
        gettext
        moreutils
        iproute2
        dig
      ];
      etc = {
        "local/netns".source = netns + "/etc/local/netns";
        "local/default/dog.netns.env".text = ''
          ENV_NETDEV=dog0
          ENV_NETNS_PROVIDER=link
          ENV_NETNS_SERVICES=kennel.service
        '';
      };
    };
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.succeed(
        "ip link add dog0 type wireguard",
        "${pkgs.dnsmasq}/bin/dnsmasq --conf-file=/dev/null --no-resolv --no-hosts "
        "--bind-interfaces --listen-address=127.0.0.53 --host-record=spot.test,192.0.2.42",
    )
    start = "systemctl start kennel"
    env = "printf '%s\\n' ENV_NETDEV=dog0 "
    gone = "test ! -e /run/netns/dog && test ! -e /run/local/netns/ns/dog && test ! -e /run/local/netns/networkd/dog/netif"

    with subtest("move waits for both the namespace and the provider"):
        for prop in ["BindsTo", "After"]:
            deps = machine.succeed(f"systemctl show 1-netns-move-link@dog -p {prop} --value")
            assert {"1-netns@dog.service", "1-link-netns@dog.service"} <= set(deps.split()), deps

    with subtest("networkd starts before the move and link configuration"):
        after = machine.succeed("systemctl show 1-netns-move-link@dog -P After").split()
        assert "1-netns-networkd@dog.service" in after, after
        for prop in ["BindsTo", "After"]:
            daemon = machine.succeed(f"systemctl show 1-netns-networkd@dog -P {prop}").split()
            assert "1-netns@dog.service" in daemon and "1-netns-move-link@dog.service" not in daemon, daemon
            link = machine.succeed(f"systemctl show 1-vnet-link-dog@dog0 -P {prop}").split()
            assert {"1-netns-networkd@dog.service", "1-netns-move-link@dog.service"} <= set(link), link

    with subtest("missing and incomplete provider files fail before the move"):
        for setup in ["true", "echo ENV_NETDEV=dog0 >/run/link.env"]:
            machine.succeed(setup, "systemctl reset-failed")
            machine.fail(start)
            machine.succeed("systemctl is-failed 1-netns-move-link@dog", "ip link show dog0")
            machine.wait_until_succeeds(gone, timeout=15)

    with subtest("an invalid address returns the interface before applying any addresses"):
        machine.succeed("systemctl reset-failed", env + "IPV4_IF=invalid >/run/link.env")
        machine.fail(start)
        machine.succeed("systemctl is-failed 1-vnet-link-dog@dog0")
        machine.wait_until_succeeds(gone, timeout=15)
        machine.succeed("ip link show dog0")
        machine.fail("ip addr show dog0 | grep 192.0.2.1")

    for unit in ["kennel", "1-link-netns@dog", "1-netns@dog"]:
        with subtest(f"start, reload and stop via {unit}"):
            machine.succeed("systemctl reset-failed", env + "IPV4_IF=192.0.2.1/32 IPV6_IF=fd00::1/128 >/run/link.env", start)
            machine.fail("ip link show dog0")
            pid = machine.succeed("systemctl show kennel -P MainPID").strip()
            networkctl = f"nsenter -t {pid} -m -n networkctl"
            machine.succeed(
                f"{networkctl} reconfigure dog0",
                "test ! -e /run/systemd/network/0-dog0.network",
                "test /proc/$(systemctl show kennel -p MainPID --value)/ns/net -ef /run/netns/dog",
                "ip -n dog -4 route show default | grep 'default dev dog0'",
                "ip -n dog -6 route show default | grep 'default dev dog0'",
                "ip -n dog addr show dog0 | grep 192.0.2.1",
                "ip -n dog addr show dog0 | grep fd00::1",
            )
            for proto in ["tcp", "udp"]:
                dns = f"1-netns-dns-{proto}@dog"
                machine.succeed(f"systemctl is-active {dns}")
                pid = machine.succeed(f"systemctl show {dns} -P MainPID").strip()
                uid = machine.succeed(f"stat -c %u /proc/{pid}").strip()
                assert uid not in ["0", machine.succeed("id -u nginx").strip()], uid
                before = machine.succeed(f"systemctl show {dns} -p Before --value")
                assert "kennel.service" in before.split(), before
                assert "1-netns-networkd@dog.service" not in before.split(), before
                assert "1-vnet-link-dog@dog0.service" not in before.split(), before

            if unit == "kennel":
                machine.succeed("systemctl restart nginx")
            for transport in ["+tcp", "+notcp"]:
                machine.wait_until_succeeds(
                    f"ip netns exec dog dig @127.0.0.53 +tries=1 +time=1 +short {transport} spot.test A | grep -Fx 192.0.2.42",
                    timeout=15,
                )

            machine.succeed(env + "IPV4_IF=192.0.2.2/32 >/run/link.env", "systemctl reload 1-link-netns@dog")
            machine.wait_until_succeeds("ip -n dog addr show dog0 | grep 192.0.2.2", timeout=15)
            machine.fail("ip -n dog addr show dog0 | grep -E '192.0.2.1|fd00::1'")
            machine.succeed(f"systemctl stop {unit}")
            machine.wait_until_succeeds(gone, timeout=15)
            machine.succeed("ip link show dog0 | grep 'state DOWN'")
            machine.fail("ip addr show dog0 | grep 192.0.2.2")
            machine.fail("systemctl is-active kennel 1-link-netns@dog 1-netns-move-link@dog 1-netns-networkd@dog 1-vnet-link-dog@dog0 1-netns-dns-{tcp,udp}@dog")
  '';
}
