{ pkgs, ... }:
let
  vpn = ../../packages/openvpn-server;
  certs = ../../packages/local-certs;
  units = vpn + "/lib/systemd/system";
in
{
  name = "openvpn-server-hosts";
  requiredFeatures.kvm = false;
  nodes.machine = {
    environment.pathsToLink = [ "/lib/libexec" ];
    environment.systemPackages = with pkgs; [
      dig
      gettext
      moreutils
      openssl
      openvpn
      (linkFarm "vpn-tools" {
        bin = certs + "/bin";
        "lib/libexec" = vpn + "/lib/libexec";
      })
    ];
    environment.etc."local/openvpn-server".source = vpn + "/etc/local/openvpn-server";
    systemd.units = {
      "1-local-cert@.service".text = builtins.readFile (
        certs + "/lib/systemd/system/1-local-cert@.service"
      );
      "0-ovpn-gen-keys.service".text = builtins.readFile (units + "/0-ovpn-gen-keys.service");
      "1-ovpn@.service".text = builtins.readFile (units + "/1-ovpn@.service");
      "resolver.service".text = ''
        [Service]
        ExecStart=${pkgs.dnsmasq}/bin/dnsmasq --keep-in-foreground --no-resolv --port=1053 --conf-file=${vpn}/etc/local/dnsmasq/conf.d/1-ovpn-hosts.conf
      ''
      + builtins.readFile (units + "/2-dnsmasq@.service.d/0-ovpn.conf");
    };
  };
  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.succeed(
        "systemctl start resolver",
        "mkdir -p /run/local/ip",
        "printf '%s\\n' IPV4_NETWORK=10.42.0.0 IPV4_NETMASK=255.255.255.0 IPV4_ADDR=10.42.0.1 "
        "IPV6_NET=fd42::/64 IPV48_NET=fd42::/48 IPV6_ADDR=fd42::1 > /run/local/ip/o-udp0.env",
        "systemctl start 1-ovpn@udp",
        "local-cert.sh --mode client --name spot.home.arpa --in-ca-pem /var/cache/local/local-certs/ovpn/ssl.pem "
        "--out-cert /run/spot.crt --out-key /run/spot.key",
        "openvpn --tls-crypt-v2 /var/lib/local/openvpn-server/tls-crypt-v2-server.key --genkey tls-crypt-v2-client /run/spot.tls",
        "systemd-run --unit=spot openvpn --client --proto udp6 --remote ::1 1194 --nobind --dev tun "
        "--ifconfig-noexec --route-noexec --explicit-exit-notify --ca /var/cache/local/local-certs/ovpn/ssl.crt "
        "--cert /run/spot.crt --key /run/spot.key --tls-crypt-v2 /run/spot.tls",
    )
    query = "dig +short @127.0.0.1 -p 1053 "
    host = "spot.o-udp0.machine.home.arpa"
    machine.wait_until_succeeds(f"{query}{host} A | grep '^10[.]42[.]0[.]'", timeout=30)
    machine.wait_until_succeeds(f"{query}{host} AAAA | grep '^fd42:'")
    for record in ["A", "AAAA"]:
        assert not machine.succeed(f"{query}spot.home.arpa {record}").strip()
    machine.succeed("systemctl stop spot")
    machine.wait_until_succeeds("test ! -e /run/local/openvpn-server/dnsmasq.d/o-udp0.spot")
    machine.wait_until_succeeds(f'test -z "$({query}{host} A)"')
    machine.succeed("systemctl is-active resolver 1-ovpn@udp")
  '';
}
