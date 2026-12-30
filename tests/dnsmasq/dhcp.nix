{ network, ... }:
{
  name = "dnsmasq-dhcp";
  nodes.machine = {
    imports = [ network.router ];
  };
  testScript = network.dhcp + ''
    link("lan", subnet=1, client=False)
    start_dnsmasq()
    address = bind_client()
    assert address.startswith("10.42.1.") and 10 <= int(address.split(".")[-1]) <= 99
    query = "ip netns exec lan dig +tries=1 @10.42.1.1 spot.lan.home.arpa A"
    assert machine.succeed(query + " +short").strip() == address
    expiry = f"""awk '$3 == "{address}" {{print $1}}' /run/local/dnsmasq/lan/leases"""
    initial = int(machine.succeed(expiry))
    renew_client(address)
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
