args:
let
  network = import ../network.nix args;
  fixture = import ./permissions.nix args;
in
{
  name = "wireguard-handshake";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [
      fixture.nodes.machine
      network.firewall
    ];
    systemd.network.enable = true;
    networking.extraHosts = "10.42.2.1 wg.example.test";
    networking.dhcpcd.denyInterfaces = [
      "wan"
      "test"
    ];
    environment.etc = {
      "local/nftables/overlay.d/3-wireguard.nft".source =
        ../../packages/wireguard/etc/local/nftables/overlay.d/3-wireguard.nft;
      "local/nftables/overlay.d/4-interfaces.nft".text = ''
        add element inet user external_ifs { wan }
        add element inet user internal_ifs { test }
        add element inet user internal_ports { tcp . 80 }
      '';
    };
  };
  testScript = network.links + ''
    machine.wait_for_open_port(80)
    machine.succeed("systemctl start fixture@test.service", "networkctl reload")
    machine.wait_until_succeeds("wg show test listen-port | grep -x 51820", timeout=20)
    link("wan", 2)
    peer = "ip netns exec wan "
    machine.succeed(peer + "ping -c1 -W2 10.42.2.1")
    machine.fail(peer + "nc -zw2 10.42.2.1 80")
    machine.succeed(
        "ip addr add 10.1.0.1/24 dev test",
        "ip link set test up",
        "install -m600 /var/cache/local/wireguard/0-spot.txt /run/spot.conf",
        "ip -n wan link add spot type wireguard",
        "umask 077 && wg-quick strip /run/spot.conf > /run/spot.wg",
        peer + "wg setconf spot /run/spot.wg",
        "ip -n wan addr add $(awk '/^Address .*10[.]1[.]/ {print $3}' /run/spot.conf) dev spot",
        "ip -n wan link set spot up",
    )
    print(machine.succeed("ip -br addr", "ip -n wan route", "wg show", peer + "wg show"))
    machine.wait_until_succeeds(peer + "ping -c1 -W1 10.1.0.1", timeout=15)
    machine.succeed("wg show test latest-handshakes | grep -E '[[:space:]][1-9][0-9]*$'")
    machine.succeed(peer + "nc -zw2 10.1.0.1 80")
    machine.fail(peer + "nc -zw2 10.42.2.1 80")
    machine.succeed("nft delete element inet user internal_ifs '{ test }'")
    machine.fail(peer + "nc -zw2 10.1.0.1 80")
    machine.succeed(peer + "ping -c1 -W1 10.1.0.1")
  '';
}
