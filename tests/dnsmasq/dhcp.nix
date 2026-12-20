{ pkgs, ... }@args:
let
  network = import ../network.nix args;
  lease = pkgs.writeShellScript "lease" ''
    case "$1" in
      bound|renew)
        ip addr replace "$ip/24" dev "$interface"
        echo "$1 $ip" >> /run/client-events
        ;;
    esac
  '';
in
{
  name = "dnsmasq-dhcp";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [ network.dnsmasq ];
    networking.firewall.allowedUDPPorts = [
      53
      67
    ];
  };
  testScript = network.links + ''
    link("lan", 1, client=False)
    start_dnsmasq()
    machine.succeed(
        "ip netns exec lan ${pkgs.busybox}/bin/udhcpc -i peer -f -n -x hostname:spot "
        "-p /run/client.pid -s ${lease} >/run/client.log 2>&1 &"
    )
    machine.wait_until_succeeds("grep '^bound ' /run/client-events", timeout=20)
    address = machine.succeed("awk '/^bound / {print $2}' /run/client-events").strip()
    assert address.startswith("10.42.1.") and 10 <= int(address.split(".")[-1]) <= 99
    query = "ip netns exec lan dig +tries=1 @10.42.1.1 spot.lan.home.arpa A"
    assert machine.succeed(query + " +short").strip() == address
    expiry = f"""awk '$3 == "{address}" {{print $1}}' /run/local/dnsmasq/lan/leases"""
    initial = int(machine.succeed(expiry))
    now = int(machine.succeed("date +%s"))
    machine.wait_until_succeeds(f"test $(date +%s) -gt {now}", timeout=5)
    machine.succeed("kill -USR1 $(cat /run/client.pid)")
    machine.wait_until_succeeds(f"grep -Fx 'renew {address}' /run/client-events", timeout=15)
    renewed = int(machine.succeed(expiry))
    assert renewed > initial
    machine.succeed("kill -TERM $(cat /run/client.pid)")
    assert machine.succeed(query + " +short").strip() == address
    machine.succeed(
        f"date -s @{renewed + 1}",
        "systemctl kill --kill-whom=main --signal=ALRM 2-dnsmasq@lan.service",
    )
    machine.wait_until_succeeds(f"test -z \"$({expiry})\"", timeout=10)
    response = machine.succeed(query + " +noall +comments")
    assert "status: NXDOMAIN" in response, response
  '';
}
