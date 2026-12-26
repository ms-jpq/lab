{ package, pkgs, ... }:
let
  wg = ../../packages/wireguard-server;
  units = wg + "/lib/systemd/system";
in
{
  name = "wireguard-server-permissions";
  requiredFeatures.kvm = false;
  nodes.machine = {
    imports = [
      (package wg).nixos
      (package ../../packages/dnsmasq).nixos
    ];
    systemd = {
      tmpfiles.packages = [
        (pkgs.linkFarm "networkd-tmpfiles" { lib = ../../packages/systemd-networkd/lib; })
      ];
      units = {
        "0-wg-private-key.service".text = builtins.readFile (units + "/0-wg-private-key.service");
        "fixture@.service".text = ''
          ${builtins.readFile (units + "/1-wg@.service.d/0-overrides.conf")}
          Type=exec
          User=systemd-network
          LoadCredentialEncrypted=
          LoadCredential=%I.wg-server:${pkgs.writeText "server" "wg.example.test"}
          Environment=IFACE=%I DOMAIN=home.arpa IPV4_NETWORK=10.1.0.0 IPV4_NETMASK=255.255.255.0
          Environment=IPV4_MINADDR=10.1.0.0 IPV4_MAXADDR=10.1.0.255 IPV4_PREFIX=24 IPV4_NET=10.1.0.0/24
          Environment=IPV6_NETWORK=fd00:0:0:1 IPV48_NET=fd00::/48
          ExecStart=sleep infinity
          ExecReload=
        '';
      };
    };
    services.nginx = {
      enable = true;
      virtualHosts.localhost.extraConfig = builtins.readFile (
        wg + "/etc/local/nginx/server.d/1-wireguard-server.nginx"
      );
    };
    environment = {
      systemPackages = with pkgs; [
        b3sum
        gettext
        gnum4
        jq
        moreutils
        perl
        (linkFarm "wg-tools" {
          "bin/envsubst2.sh" = "${../../packages/unix}/bin/envsubst2.sh";
          "bin/sponge2.sh" = "${../../packages/unix}/bin/sponge2.sh";
          "bin/read-list.sh" = "${../../packages/unix}/bin/read-list.sh";
          "lib/libexec/m4" = ../../packages/unix/lib/libexec/m4;
          "lib/libexec/wireguard-server/alloc.sh" = wg + "/lib/libexec/wireguard-server/alloc.sh";
          "lib/libexec/vnet/ip64alloc.sh" = ../../packages/vnet/lib/libexec/vnet/ip64alloc.sh;
        })
      ];
      etc = {
        "local/default/test.wg.env".text = "spot\n";
        "local/wireguard-server".source = wg + "/etc/local/wireguard-server";
      };
    };
  };
  testScript = ''
    machine.wait_for_open_port(80)
    cache = "/var/cache/local/wireguard-server"
    state = "/var/lib/local/wireguard-server"
    netdev = "/run/systemd/network/0-test.netdev"
    hostsdir = "/run/local/wireguard-server/dnsmasq.d"
    hosts = f"{hostsdir}/test.hosts"
    for _ in range(2):
        machine.succeed("systemctl restart fixture@test.service")
        credential = "/run/credentials/fixture@test.service/test.wg-server"
        machine.succeed(f"runuser -u systemd-network -- cat {credential} >/dev/null")
        for user in ["nginx", "dnsmasq", "nobody"]:
            machine.fail(f"runuser -u {user} -- cat {credential} >/dev/null")
        machine.succeed(f"test $(stat -c %a {cache}) = 750")
        machine.succeed(f"test -z \"$(find {cache} -type f ! -perm 0640 -print -quit)\"")
        machine.succeed(f"test $(stat -c %a {netdev}) = 600")
        machine.succeed(f"runuser -u systemd-network -- test -r {netdev}")
        machine.succeed(f"runuser -u nginx -- test -r {cache}/0-spot.netdev")
        machine.fail(f"runuser -u nobody -- test -r {cache}/0-spot.txt")
        machine.fail(f"runuser -u nginx -- test -r {state}/self.key", f"runuser -u nginx -- test -r {netdev}")
        machine.succeed(f"runuser -u dnsmasq -- grep -q 'spot[.]wg' {hosts}")
        machine.succeed(f"test $(stat -c %a {hosts}) = 644")
        for user in ["dnsmasq", "nobody"]:
            machine.fail(f"runuser -u {user} -- test -w {hosts}", f"runuser -u {user} -- test -w {hostsdir}")
        machine.succeed(f"curl -fsS http://localhost/wireguard/0-spot.txt | cmp - {cache}/0-spot.txt")
    machine.succeed("systemctl stop fixture@test.service", f"test ! -e {netdev}")
  '';
}
