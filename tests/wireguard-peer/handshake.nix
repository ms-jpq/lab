{
  network,
  package,
  pkgs,
  ...
}:
let
  wg = ../../packages/wireguard-peer;
  units = wg + "/lib/systemd/system";
in
{
  name = "wireguard-peer-handshake";
  nodes.machine = {
    imports = [
      (package wg).nixos
      network.firewall
    ];
    systemd.tmpfiles.rules = [ "d /run/systemd/network 0755 systemd-network systemd-network -" ];
    systemd.units = {
      "1-wg-peer@.service".text =
        builtins.replaceStrings [ "%t/local/credentials.sock" ] [ "/run/%I.cred" ]
          (builtins.readFile (units + "/1-wg-peer@.service"));
      "1-wg-reresolve@.service".text = builtins.readFile (units + "/1-wg-reresolve@.service");
      "1-wg-reresolve@.timer".text = builtins.readFile (units + "/1-wg-reresolve@.timer");
    };
    environment.systemPackages = [
      (pkgs.linkFarm "wg-tools" { "lib/libexec/wireguard-peer" = wg + "/lib/libexec/wireguard-peer"; })
    ];
    services.nginx.enable = true;
    systemd.network.enable = true;
    services.nginx.virtualHosts.localhost.locations."/".extraConfig = "return 200 'ok';";
    networking = {
      useDHCP = false;
      extraHosts = "10.42.2.1 wg.example.test";
      dhcpcd.denyInterfaces = [
        "wan"
        "w-spot"
      ];
    };
    environment.etc = {
      "local/nftables/overlay.d/3-wireguard-peer.nft".source =
        ../../packages/wireguard-peer/etc/local/nftables/overlay.d/3-wireguard-peer.nft;
      "local/nftables/overlay.d/4-interfaces.nft".text = ''
        add element inet user external_ifs { wan }
        add element inet user authorized_input_ifs { w-spot }
        add element inet user restricted_input_ports { tcp . 80 }
      '';
    };
  };
  testScript = network.links + ''
    machine.wait_for_unit("nginx.service")
    machine.succeed("curl -fsS http://localhost/")
    machine.succeed("umask 077; wg genkey > /run/wan.key")
    for name, index in [("spot", 1), ("rover", 2)]:
        routing = "Table = 51820\\nFwMark = 0x0000ca6c\\n" if name == "rover" else ""
        machine.succeed(
            f"""printf '[Interface]\\nPrivateKey = %s\\nAddress = 10.{index}.0.1/24, fd00:{index}::1/64\\nListenPort = 5182{index-1}\\n{routing}[Peer]\\nPublicKey = %s\\nAllowedIPs = 10.{index}.0.2/32, fd00:{index}::2/128\\nEndpoint = wg.example.test:12345\\n' "$(wg genkey)" "$(wg pubkey < /run/wan.key)" | systemd-creds encrypt --with-key=host --name={name}.wg.conf - /run/{name}.cred""",
            f"systemctl start 1-wg-peer@{name}.service",
            f"systemctl is-active 1-wg-reresolve@{name}.timer",
            f"test $(stat -c %a /run/systemd/network/0-w-{name}.netdev) = 600",
        )
        machine.fail(f"runuser -u nobody -- test -r /run/systemd/network/0-w-{name}.netdev")
        machine.wait_until_succeeds(f"ip -6 addr show dev w-{name} | grep -q 'fd00:{index}::1/64'")
    machine.wait_until_succeeds("ip rule | grep -F 'from 10.2.0.1 lookup 51820'")
    machine.wait_until_succeeds("ip -6 rule | grep -F 'from fd00:2::1 lookup 51820'")
    machine.succeed(
        "test $(wg show w-rover fwmark) = 0xca6c",
        "systemctl stop 1-wg-peer@rover.service",
        "test ! -e /run/systemd/network/0-w-rover.netdev",
        "test ! -e /run/systemd/network/0-w-rover.network",
        "wg set w-spot peer $(wg pubkey < /run/wan.key) endpoint 127.0.0.1:12345",
        "systemctl start 1-wg-reresolve@spot.service",
        "wg show w-spot endpoints | grep -F '10.42.2.1:12345'",
    )
    machine.fail("ip link show w-rover", "systemctl is-active 1-wg-reresolve@rover.timer")
    link("wan", 2)
    peer = "ip netns exec wan "
    machine.succeed(peer + "ping -c1 -W2 10.42.2.1")
    machine.fail(peer + "nc -zw2 10.42.2.1 80")
    machine.succeed(
        "ip -n wan link add spot type wireguard",
        "ip netns exec wan wg set spot listen-port 12345 private-key /run/wan.key peer $(wg show w-spot public-key) allowed-ips 10.1.0.1/32 endpoint 10.42.2.1:51820",
        "ip -n wan addr add 10.1.0.2/24 dev spot",
        "ip -n wan link set spot up",
    )
    machine.wait_until_succeeds(peer + "ping -c1 -W1 10.1.0.1", timeout=15)
    machine.succeed("wg show w-spot latest-handshakes | grep -E '[[:space:]][1-9][0-9]*$'")
    machine.succeed(peer + "nc -zw2 10.1.0.1 80")
    machine.fail(peer + "nc -zw2 10.42.2.1 80")
    machine.succeed("nft delete element inet user authorized_input_ifs '{ w-spot }'")
    machine.fail(peer + "nc -zw2 10.1.0.1 80")
    machine.succeed(peer + "ping -c1 -W1 10.1.0.1")
  '';
}
