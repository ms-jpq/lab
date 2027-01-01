{ pkgs, package, ... }:
let
  vpn = ../../packages/openvpn-server;
  certs = ../../packages/local-certs;
  units = vpn + "/lib/systemd/system";
  client = ../../packages/openvpn-client/lib/systemd/system;
  generator = ../../packages/openvpn-client/lib/systemd/system-generators/openvpn-client.sh;
  server = "machine.lan0.machine.home.arpa";
  profile = pkgs.writeText "spot.ovpn" ''
    client
    verb 4
    tls-crypt-v2 /run/spot.tcv2
    proto udp6
    remote ::1 1194
    nobind
    dev spot
    dev-type tun
    disable-dco
    ifconfig-noexec
    route-noexec
    explicit-exit-notify
    ca /etc/local/mtls/intermediate.crt
    cert /run/spot.pem
    key /run/spot.pem
    remote-cert-tls server
    verify-x509-name ${server} name
  '';
in
{
  name = "openvpn-server-hosts";
  nodes.machine = {
    users = (package ../../packages/openvpn).nixos.users;
    networking.useNetworkd = true;
    systemd = {
      tmpfiles = {
        rules = [ "d /run/systemd/network 0755 systemd-network systemd-network -" ];
        packages = [ (pkgs.linkFarm "openvpn-tmpfiles" { lib = vpn + "/lib"; }) ];
      };
      units = {
        "1-tun@.service".text = builtins.readFile (
          ../../packages/vnet + "/lib/systemd/system/1-tun@.service"
        );
        "1-ovpn-client@.service".text =
          builtins.replaceStrings [ "%t/local/credentials.sock" ] [ "/run/spot.cred" ]
            (builtins.readFile (client + "/1-ovpn-client@.service"));
        "2-ovpn-client@.service".text =
          builtins.readFile (client + "/!2-ovpn-client@.service")
          +
            builtins.replaceStrings
              [
                "mtls.pem:%t/local/credentials.sock"
                "tls-crypt-v1-server.key:%t/local/credentials.sock"
                "%I.openvpn-client:%t/local/credentials.sock"
              ]
              [
                "mtls.pem:/run/spot-mtls.cred"
                "tls-crypt-v1-server.key:/run/tls-crypt.cred"
                "%I.openvpn-client:/run/%I.openvpn-client.cred"
              ]
              (builtins.readFile (client + "/2-ovpn-client@.service.d/1-overrides.conf"));
        "1-ovpn-reload.path".text = builtins.readFile (units + "/1-ovpn-reload.path");
        "1-ovpn-reload.service".text = builtins.readFile (units + "/1-ovpn-reload.service");
        "1-ovpn-routes.service".text = builtins.readFile (units + "/1-ovpn-routes.service");
        "1-ovpn-routes.timer" = {
          text = builtins.readFile (units + "/1-ovpn-routes.timer");
          wantedBy = [ "timers.target" ];
        };
        "0-ovpn-tls-cryptv2.service".text = builtins.readFile (units + "/0-ovpn-tls-cryptv2.service");
        "1-local-cert@.service".text = builtins.readFile (
          certs + "/lib/systemd/system/1-local-cert@.service"
        );
        "1-ovpn@.service".text =
          builtins.replaceStrings
            [ "mtls.pem:%t/local/credentials.sock" "tls-crypt-v1-server.key:%t/local/credentials.sock" ]
            [ "mtls.pem:/run/mtls.cred" "tls-crypt-v1-server.key:/run/tls-crypt.cred" ]
            (builtins.readFile (units + "/1-ovpn@.service"));
        "resolver.service".text = ''
          [Service]
          ExecStart=${pkgs.dnsmasq}/bin/dnsmasq --keep-in-foreground --no-resolv --port=1053 --conf-file=${vpn}/etc/local/dnsmasq/conf.d/1-ovpn-hosts.conf
        '';
      };
    };
    services.resolved.enable = true;
    environment = {
      systemPackages = with pkgs; [
        age
        dig
        gettext
        gnum4
        libossp_uuid
        moreutils
        openssh
        openssl
        openvpn
        python3
        (linkFarm "vpn-tools" {
          "bin/x509.sh" = certs + "/bin/x509.sh";
          "bin/envsubst2.sh" = ../../packages/unix/bin/envsubst2.sh;
          "bin/sponge2.sh" = ../../packages/unix/bin/sponge2.sh;
          "lib/libexec/openvpn-client" = ../../packages/openvpn-client/lib/libexec/openvpn-client;
          "lib/libexec/openvpn-server" = vpn + "/lib/libexec/openvpn-server";
          "lib/libexec/local-certs" = certs + "/lib/libexec/local-certs";
        })
      ];
      etc = {
        "local/openvpn".source = pkgs.runCommand "openvpn-profiles" { } ''
          mkdir -p "$out"
          cp -- ${../../packages/openvpn/etc/local/openvpn}/*.ovpn "$out/"
          ${pkgs.gnum4}/bin/m4 --prefix-builtins --fatal-warnings '-DENV_OVPN_ROUTE_IFS=lan*' ${../../packages/unix/lib/libexec/m4/prelude.m4} ${vpn}/etc/local/openvpn/route-ifs.m4.conf > "$out/route-ifs.conf"
          chmod u+w "$out/mtls-client.ovpn"
          printf -- '%s\n' ifconfig-noexec route-noexec >> "$out/mtls-client.ovpn"
        '';
        "local/openvpn-client".source = ../../packages/openvpn-client/etc/local/openvpn-client;
        "local/vnet".source = ../../packages/vnet/etc/local/vnet;
      };
    };
  };
  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.wait_for_unit("1-ovpn-routes.timer")
    from ipaddress import ip_network
    udp6 = ip_network("fd42::/64").exploded
    tcp6 = ip_network("fd43::/64").exploded
    lan6 = ip_network("fd42:1::/64").exploded
    hostsdir = "/run/local/openvpn-server/dnsmasq.d"
    machine.succeed(
        "systemctl start resolver",
        f"touch {hostsdir}/.watch",
        "for dev in lan0 lan1 wan0 o-tcp0; do ip link add $dev type dummy && ip link set $dev up; done",
        "ip address add 10.43.0.1/24 dev o-tcp0",
        "ip address add fd43::1/64 dev o-tcp0 nodad",
        "resolvectl domain o-tcp0 '~o-tcp0.machine.home.arpa'",
        "ip address add 192.168.42.1/24 dev lan0",
        "ip route add 10.42.0.0/24 dev lan0",
        "ip -6 route add fd42::/64 dev lan1",
        "ip address add fd42:1::1/64 dev lan1 nodad",
        "ip address add 192.0.2.1/24 dev lan0",
        "ip address add 2001:db8::1/64 dev lan1 nodad",
        "ip address add 172.16.42.1/24 dev wan0",
        "resolvectl domain lan0 '~lan0.machine.home.arpa' '~home.arpa' '~cluster.home.arpa' '~lab.test' '~.'",
        "resolvectl domain wan0 '~wan0.machine.home.arpa'",
        "mkdir -p /run/local/ip /etc/local/mtls",
        "umask 077 && KEY=$(x509.sh --mode ca --name lab --out-cert /etc/local/mtls/intermediate.crt) "
        '&& cat /etc/local/mtls/intermediate.crt - <<< "$KEY" > /run/ca.pem',
        "printf '%s\\n' IPV4_NETWORK=10.42.0.0 IPV4_NETMASK=255.255.255.0 IPV4_ADDR=10.42.0.1 "
        f"IPV6_NET={udp6} IPV48_NET=fd42::/48 IPV6_ADDR=fd42::1 > /run/local/ip/o-udp0.env",
    )
    for peer, fqdn in [("machine", "${server}"), ("spot", "spot.lan0.router.home.arpa")]:
        machine.succeed(
            f"umask 077 && KEY=$(x509.sh --mode peer --name {fqdn} --in-ca-cert /etc/local/mtls/intermediate.crt --out-cert /run/{peer}.crt < /run/ca.pem) "
            f'&& cat /run/{peer}.crt - <<< "$KEY" > /run/{peer}.pem'
        )
    machine.succeed(
        "systemd-creds encrypt --with-key=host --name=mtls.pem /run/machine.pem /run/mtls.cred",
        "openvpn --genkey tls-crypt | systemd-creds encrypt --with-key=host --name=tls-crypt-v1-server.key - /run/tls-crypt.cred",
        "systemctl start 1-ovpn@udp",
        "test $(stat -c %U /run/local/openvpn-server/udp/ca.bundle.crt) = openvpn",
        "test $(stat -c %U /run/local/openvpn-server/routes/routes.conf) = systemd-network",
        f"test $(stat -c %U {hostsdir}) = openvpn",
        "systemctl is-active 1-ovpn-reload.path",
        "cat /etc/local/mtls/intermediate.crt /var/cache/local/local-certs/ovpn/local.crt | cmp - /run/local/openvpn-server/udp/ca.bundle.crt",
        "test ! -e /run/local/local-certs/ovpn",
        "test -s /var/cache/local/local-certs/ovpn/local.pem.cred",
        "test ! -e /var/cache/local/local-certs/ovpn/local.key",
        "test ! -e /var/cache/local/local-certs/ovpn/local.pem",
        "cp /var/cache/local/local-certs/ovpn/local.pem.cred /run/original.cred",
        "systemctl restart 1-ovpn@udp.service",
        f"test -f {hostsdir}/.watch",
        "cmp /run/original.cred /var/cache/local/local-certs/ovpn/local.pem.cred",
    )
    with subtest("guest profiles verify the internal name when dialing a public endpoint"):
        machine.succeed(
            "m4 --prefix-builtins --fatal-warnings -DENV_INTERNAL_FQDN=${server} -DSEC_OVPN_SERVER_NAME=vpn.example.org "
            "${../../packages/unix/lib/libexec/m4}/prelude.m4 ${vpn}/etc/local/credentials/openvpn-server.m4.name > /run/openvpn-server.name",
            "systemd-run --wait --unit=guest --setenv=PATH=/run/current-system/sw/bin "
            "--property=LoadCredential=openvpn-server.name:/run/openvpn-server.name "
            "--property=LoadCredentialEncrypted=tls-crypt-v2-server.key:/var/cache/local/openvpn/tls-crypt-v2-server.key.cred "
            "--property=LoadCredentialEncrypted=local.pem:/var/cache/local/local-certs/ovpn/local.pem.cred "
            "bash -c '${vpn}/etc/local/cgi/bin/ovpn.client.sh 3<>/run/guest.ovpn'",
            "grep -Fx 'verify-x509-name ${server} name' /run/guest.ovpn",
            "grep -Fx 'remote vpn.example.org 1194 udp' /run/guest.ovpn",
            "grep -Fx 'remote vpn.example.org 1194 tcp' /run/guest.ovpn",
            "sed -n '/^<cert>$/,/^<\\/cert>$/p' /run/guest.ovpn | openssl verify -purpose sslclient -CAfile /run/local/openvpn-server/udp/ca.bundle.crt",
        )
    machine.succeed(
        "systemd-run --wait --unit=spot-key "
        "--property=LoadCredentialEncrypted=tls-crypt-v2-server.key:/var/cache/local/openvpn/tls-crypt-v2-server.key.cred "
        "openvpn --tls-crypt-v2 /run/credentials/spot-key.service/tls-crypt-v2-server.key --genkey tls-crypt-v2-client /run/spot.tcv2",
        "chown openvpn /run/spot.pem /run/spot.tcv2",
        "chmod 0644 /etc/local/mtls/intermediate.crt /run/spot.crt",
        "systemd-creds encrypt --with-key=host --name=spot.ovpn ${profile} /run/spot.cred",
        "systemctl start 1-ovpn-client@spot",
        r"systemctl is-active '1-tun@o\x2dspot'",
        "test -f /run/systemd/network/0-o-spot.netdev",
        "test $(cat /sys/class/net/o-spot/group) = $(id -g systemd-network)",
        "ip tuntap show dev o-spot | grep 'o-spot: tun'",
    )
    after = machine.succeed("systemctl show -p After --value 1-ovpn-reload.path").split()
    assert "1-ovpn-routes.service" not in after
    query = "dig +short @127.0.0.1 -p 1053 "
    current = "/run/local/openvpn-server/routes/routes.conf"
    machine.succeed(f"grep -F 'o-tcp0.machine.home.arpa' {current}")
    machine.succeed(f"grep -F 'route 10.42.0.0 255.255.255.0' {current}", f"grep -F 'route-ipv6 {udp6}' {current}")
    host = "spot.o-udp0.machine.home.arpa"
    machine.wait_until_succeeds(f"{query}{host} A | grep '^10[.]42[.]0[.]'", timeout=30)
    machine.wait_until_succeeds(f"{query}{host} AAAA | grep '^fd42:'")
    push = "journalctl -u 1-ovpn-client@spot.service -o cat | grep PUSH_REPLY"
    machine.wait_until_succeeds(push)
    reply = machine.succeed(push)
    assert "dns server 0 address fd42::1 10.42.0.1" in reply
    assert "dns server 0 resolve-domains lan0.machine.home.arpa" in reply
    assert "dns server 0 resolve-domains o-tcp0.machine.home.arpa" in reply
    assert "route 10.43.0.0 255.255.255.0" in reply
    assert f"route-ipv6 {tcp6}" in reply
    assert "route 10.42.0.0 255.255.255.0" not in reply
    assert f"route-ipv6 {udp6}" not in reply
    assert "dns server 0 resolve-domains home.arpa" in reply
    assert "dns server 0 resolve-domains cluster.home.arpa" in reply
    assert "dns server 0 resolve-domains lab.test" in reply
    assert "dns server 0 resolve-domains ." not in reply
    assert "wan0.machine.home.arpa" not in reply
    assert "route 192.168.42.0 255.255.255.0" in reply
    assert f"route-ipv6 {lan6}" in reply
    assert "192.0.2.0" not in reply
    assert "2001:db8:" not in reply
    assert "172.16.42.0" not in reply
    assert "fe80:" not in reply
    for record in ["A", "AAAA"]:
        assert not machine.succeed(f"{query}spot.home.arpa {record}").strip()
    target = machine.succeed(f"stat -c %i {current}")
    pid = "systemctl show -p MainPID --value 1-ovpn@udp.service"
    before = machine.succeed(pid)
    machine.succeed("systemctl start 1-ovpn-routes.service")
    assert machine.succeed(f"stat -c %i {current}") == target
    machine.succeed(
        "ip address del 192.168.42.1/24 dev lan0",
        "ip address add 192.168.43.1/24 dev lan0",
        "systemctl start 1-ovpn-routes.service",
        f"grep -F 'route-ipv6 {lan6}' {current}",
    )
    assert machine.succeed(f"stat -c %i {current}") != target
    updated = push + " | grep -F 'route 192.168.43.0'"
    machine.wait_until_succeeds(updated, timeout=90)
    assert "route 192.168.42.0" not in machine.succeed(updated)
    assert machine.succeed(pid) == before
    machine.fail("systemctl is-active 1-ovpn@tcp.service")
    machine.succeed("systemctl stop 1-ovpn-client@spot")
    machine.wait_until_succeeds("test ! -e /sys/class/net/o-spot")
    machine.wait_until_succeeds("test ! -e /run/systemd/network/0-o-spot.netdev")
    machine.wait_until_succeeds("test ! -e /run/local/openvpn-server/dnsmasq.d/o-udp0.spot")
    machine.wait_until_succeeds(f'test -z "$({query}{host} A)"')
    with subtest("machine client uses the peer certificate and shared TLS Crypt key"):
        machine.succeed(
            "systemd-creds encrypt --with-key=host --name=mtls.pem /run/spot.pem /run/spot-mtls.cred",
            "mkdir -p /etc/ssh /etc/local/credentials",
            "test -f /etc/ssh/ssh_host_ed25519_key || ssh-keygen -q -t ed25519 -N \"\" -f /etc/ssh/ssh_host_ed25519_key",
            "echo '${server}@::1' | age -R /etc/ssh/ssh_host_ed25519_key.pub -o /etc/local/credentials/machine.openvpn-client.age",
            "echo 'spot-1.example.org@spot.example.com' | age -R /etc/ssh/ssh_host_ed25519_key.pub -o /etc/local/credentials/spot-1.openvpn-client.age",
            "age -d -i /etc/ssh/ssh_host_ed25519_key /etc/local/credentials/machine.openvpn-client.age | systemd-creds encrypt --with-key=host --name=machine.openvpn-client - /run/machine.openvpn-client.cred",
            "${generator} /run/systemd/system",
            "test ! -e /run/systemd/system/2-ovpn-client@machine.service.d/remote.env",
            r"test -L '/run/systemd/system/multi-user.target.wants/2-ovpn-client@spot\x2d1.service'",
            "test -L /run/systemd/system/multi-user.target.wants/2-ovpn-client@machine.service",
            "test ! -e /run/systemd/system/multi-user.target.wants/1-ovpn-client@machine.service",
            "systemctl daemon-reload",
            "systemctl start 2-ovpn-client@machine",
        )
        machine.wait_until_succeeds(f"{query}{host} A | grep '^10[.]42[.]0[.]'", timeout=30)
        machine.wait_until_succeeds("resolvectl dns o-machine | grep -F '10.42.0.1'", timeout=30)
        machine.succeed(
            "resolvectl dns o-machine | grep -F 'fd42::1'",
            "resolvectl domain o-machine | grep -F '~machine.home.arpa'",
            "resolvectl domain o-machine | grep -F '~o-tcp0.machine.home.arpa'",
            "resolvectl domain o-machine | grep -F '~cluster.home.arpa'",
            "resolvectl domain o-machine | grep -F '~lab.test'",
            "resolvectl default-route o-machine | grep -w no",
            "systemctl is-active 2-ovpn-client@machine",
            r"systemctl is-active '1-tun@o\x2dmachine'",
            "grep -Fx 'dev o-machine' /run/local/openvpn-client/machine/mtls-client.ovpn",
            "grep -Fx 'remote ::1 1194 udp' /run/local/openvpn-client/machine/mtls-client.ovpn",
            "grep -Fx 'verify-x509-name ${server} name' /run/local/openvpn-client/machine/mtls-client.ovpn",
            "systemctl stop 2-ovpn-client@machine",
        )
        machine.wait_until_succeeds("test ! -e /sys/class/net/o-machine")
        machine.succeed("test ! -e /run/systemd/network/0-o-machine.network")
        machine.fail("systemctl is-active 2-ovpn-client@machine")
        machine.succeed("test ! -e /run/local/openvpn-client/machine/mtls-client.ovpn")
    machine.succeed("systemctl is-active resolver 1-ovpn@udp")
  '';
}
