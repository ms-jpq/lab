{ pkgs, ... }@args:
let
  network = import ../network.nix args;
  client = pkgs.writeShellScript "lease" ''
    case "$1" in
      bound|renew) ip addr replace "$ip/24" dev "$interface" ;;
    esac
  '';
  router = ../../packages/router;
  forwards = pkgs.runCommand "forward.conf" { nativeBuildInputs = [ pkgs.gnum4 ]; } ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    m4 --prefix-builtins --fatal-warnings --define=ENV_HOST_FORWARD_LIST='spot.lan.home.arpa@tcp*18080:8080,spot.lan.home.arpa@udp*5000' ${../../packages/unix/lib/libexec/m4}/prelude.m4 ${router}/etc/local/router/forward.m4.conf > "$out"
  '';
in
{
  name = "router-leases";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [ network.router ];
    environment = {
      systemPackages = [
        (pkgs.linkFarm "router-tools" {
          "lib/libexec/router/port-fwd.sh" = router + "/lib/libexec/router/port-fwd.sh";
        })
      ];
      etc."local/router/forward.conf".source = forwards;
    };
  };

  testScript = network.links + ''
    link("lan", 1, client=False)
    machine.succeed(
        "mkdir -p /run/local/dnsmasq/lan/conf.d",
        "cp ${router}/etc/local/dnsmasq/conf.d/1-forward.conf /run/local/dnsmasq/lan/conf.d/",
    )
    start_dnsmasq()
    ipv4 = "nft -n list map inet user fw_v4"
    ipv6 = "nft -n list map inet user fw_v6"
    passes = "nft -n list set inet user pass_v6"
    hook = "DNSMASQ_DOMAIN=lan.home.arpa /run/current-system/sw/lib/libexec/router/port-fwd.sh"
    empty = " | awk '/elements/ { exit 1 }'"

    with subtest("dnsmasq installs and renews IPv4 forwards"):
        machine.succeed(
            "ip netns exec lan ${pkgs.busybox}/bin/udhcpc -i peer -f -n -x hostname:spot "
            "-p /run/client.pid -s ${client} >/run/client.log 2>&1 &"
        )
        machine.wait_until_succeeds(ipv4 + " | grep '10.42.1.'", timeout=20)
        address = machine.succeed("awk '/spot/ {print $3}' /run/local/dnsmasq/lan/leases").strip()
        rules = machine.succeed(ipv4)
        assert address and f": {address} . 8080" in rules and f": {address} . 5000" in rules, rules
        assert "timeout" in rules and "expires" in rules, rules
        machine.succeed("nft flush map inet user fw_v4", "sleep 2", "kill -USR1 $(cat /run/client.pid)")
        machine.wait_until_succeeds(ipv4 + f" | grep -F {address}", timeout=15)

    with subtest("replay leases after a firewall flush"):
        machine.succeed("nft flush map inet user fw_v4", "systemctl reload 2-dnsmasq@lan.service")
        machine.wait_until_succeeds(ipv4 + f" | grep -F {address}", timeout=10)

    with subtest("DHCP release removes both forwards before timeout"):
        machine.succeed("kill -USR2 $(cat /run/client.pid)")
        machine.wait_until_succeeds(ipv4 + empty, timeout=10)

    with subtest("renewal replaces the target and unrelated events leave it alone"):
        machine.succeed(
            f"DNSMASQ_TIME_REMAINING=60 {hook} old mac 192.0.2.6 SPOT",
            f"DNSMASQ_TIME_REMAINING=60 {hook} add mac 192.0.2.8 other",
            f"{hook} del mac {address} other",
            f"{hook} old mac 192.0.2.9",
        )
        rules = machine.succeed(ipv4)
        assert "192.0.2.6" in rules and address not in rules and "192.0.2.8" not in rules, rules
        machine.fail(f"DNSMASQ_TIME_REMAINING=60 {hook} old mac 999.999.999.999 spot")
        assert "192.0.2.6" in machine.succeed(ipv4)

    with subtest("release removes only the matching IPv6 address"):
        for ip in ["fd42::4", "2001:db8::4", "2001:db8::5"]:
            machine.succeed(f"DNSMASQ_TIME_REMAINING=60 {hook} add duid {ip} spot")
        machine.succeed(f"{hook} del duid fd42::4 spot", f"{hook} del duid 2001:db8::4 spot")
        assert "elements" not in machine.succeed(ipv6)
        allowed = machine.succeed(passes)
        assert "2001:db8::4" not in allowed and "2001:db8::5" in allowed, allowed

    with subtest("ULA forwards and public IPv6 access expire independently of IPv4"):
        for ip in ["fd42::4", "2001:db8::4", "2001:db8::5"]:
            machine.succeed(f"DNSMASQ_TIME_REMAINING=5 {hook} add duid {ip} spot")
        rules = machine.succeed(ipv6)
        assert "fd42::4" in rules and "2001:db8:" not in rules, rules
        allowed = machine.succeed(passes)
        assert "6 . 8080 . 2001:db8::4" in allowed and "17 . 5000 . 2001:db8::4" in allowed, allowed
        assert "18080" not in allowed, allowed
        assert "fd42::4" not in allowed and "2001:db8::4" in allowed and "2001:db8::5" in allowed, allowed
        for query in [ipv6, passes]:
            machine.wait_until_succeeds(query + empty, timeout=15)
        assert "192.0.2.6" in machine.succeed(ipv4)
  '';
}
