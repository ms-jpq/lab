{ network, ... }@args:
let
  fixture = import ./permissions.nix args;
in
{
  name = "wireguard-server-handshake";
  nodes.machine = {
    imports = [
      fixture.nodes.machine
      network.firewall
    ];
    systemd.network.enable = true;
    services.nginx.virtualHosts.localhost.locations."/".extraConfig = "return 200 'ok';";
    networking = {
      useDHCP = false;
      extraHosts = "10.42.2.1 wg.example.test";
      dhcpcd.denyInterfaces = [
        "wan"
        "test"
      ];
    };
    environment.etc = {
      "local/nftables/overlay.d/3-wireguard-server.nft".source =
        ../../packages/wireguard-server/etc/local/nftables/overlay.d/3-wireguard-server.nft;
      "local/nftables/overlay.d/4-interfaces.nft".text = ''
        add element inet user external_ifs { wan }
        add element inet user authorized_input_ifs { test }
        add element inet user restricted_input_ports { tcp . 80 }
      '';
    };
  };
  testScript = network.links + ''
    machine.wait_for_unit("nginx.service")
    machine.succeed("curl -fsS http://localhost/")
    machine.succeed("systemctl start fixture@test.service", "networkctl reload")
    machine.wait_until_succeeds("wg show test listen-port | grep -x 51820", timeout=20)
    link("wan", 2)
    peer = "ip netns exec wan "
    machine.succeed(peer + "ping -c1 -W2 10.42.2.1")
    machine.fail(peer + "nc -zw2 10.42.2.1 80")
    machine.succeed(
        "ip addr add 10.1.0.1/24 dev test",
        "ip link set test up",
        "install -m600 /var/cache/local/wireguard-server/0-spot.txt /run/spot.conf",
        "ip -n wan link add spot type wireguard",
        "wg-quick strip /run/spot.conf | ip netns exec wan wg setconf spot /dev/stdin",
        "ip -n wan addr add $(awk '/^Address .*10[.]1[.]/ {print $3}' /run/spot.conf) dev spot",
        "ip -n wan link set spot up",
    )
    machine.wait_until_succeeds(peer + "ping -c1 -W1 10.1.0.1", timeout=15)
    machine.succeed("wg show test latest-handshakes | grep -E '[[:space:]][1-9][0-9]*$'")
    machine.succeed(peer + "nc -zw2 10.1.0.1 80")
    machine.fail(peer + "nc -zw2 10.42.2.1 80")
    machine.succeed("nft delete element inet user authorized_input_ifs '{ test }'")
    machine.fail(peer + "nc -zw2 10.1.0.1 80")
    machine.succeed(peer + "ping -c1 -W1 10.1.0.1")
  '';
}
